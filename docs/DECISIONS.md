# Decisions
- 2026-12-17: Extended bible wins over the original design on conflict (per master prompt).
- 2026-12-17: Existing Rojo scaffold (default.project.json, src/* READMEs, rokit rojo 7.7.1) is preserved and extended, not replaced.
- 2026-12-17: Wally `Packages/` is not mapped in default.project.json until `wally install` exists, so `rojo build` keeps working. Phase 0 adds the mapping with the packages.
- 2026-12-17: docs/ORIGINAL_DESIGN.md is missing from the repo (user to provide); docs are seeded from the bible only.
- 2026-12-17: Existing CLAUDE.md rules kept; "strict typing where practical" tightened to --!strict in every module per the bible.
- 2026-12-17: No Roblox Studio MCP is connected; world/models will be generated as Luau code synced by Rojo.
- 2026-12-17: Toolchain (rojo/selene/stylua/luau) is not installed on the dev machine. Verification is `tools/static_check.py` (requires, strict headers, remote/loc/config cross-references) + `tools/economy_sim.py`. Luau specs in ServerStorage/Tests run in Studio via the test runner, not in CI yet.
- 2026-12-17: Unit specs live in ServerStorage/Tests (server-only, never shipped to clients) instead of a top-level tests/ folder.
- 2026-12-17: Zombies use R15-style Humanoid rigs from ModelFactory (pathfinding + Humanoid:MoveTo) instead of custom movers; budget <60 parts each.
- 2026-12-17: Config validation runs through `Config.validateAll()` at server boot (+ a spec) instead of a separate `tools/validate_configs.luau`.
- 2026-12-17: Vehicle physics are client-owned for the driver (network ownership of the chassis, arcade raycast suspension). The server validates speed/position deltas, reclaims ownership after repeated violations, and owns turret fire, ammo, fuel, damage and crew bonuses.
- 2026-12-17: Helicopters use LinearVelocity + AlignOrientation with three assist levels (setting `flightAssist`); the rotor RPM is server-owned and scales lift, so a dead engine autorotates.
- 2026-12-17: The convoy truck in escort missions is an anchored, server-tweened MULE along a waypoint path (deterministic, cheap, can't be flipped by physics).
- 2026-12-17: Zones C and D are built from data (Config.ZoneLayouts) by WorldChunks/LayoutBuilder with a deterministic seeded scatter, so their layout can be tuned without code changes.
- 2026-12-17: Skill effects are published as `Skill_<Stat>` player attributes and read through Logic/Perks on both sides (temporary buffs use the plain attribute name), so client prediction matches the server.
- 2026-12-17: Daily/weekly operations are picked deterministically from the UTC day/week number, so every server shows the same set without a datastore lookup.
- 2026-12-17: Reputation gates are checked in Logic/Shops.canBuy (shared), so the UI shows the same "needs faction rank" reason the server enforces.
- 2026-12-17: Juggernaut boss is a separate config entry (IronJuggernaut, tier boss, 5 plates) so the roaming Juggernaut miniboss stays balanced independently.
- 2026-12-17: Tutorial disabled by user request via a Balance flag rather than deleting TutorialController/StoryService code (rule: don't delete features). Profiles get `tutorialDone = true` without the reward.
- 2026-12-17: Realistic gun art comes from Roblox Studio's built-in mesh generator; the resulting real asset ids are stored as `.rbxmx` models in `src/ServerStorage/ArtLibrary/Weapons` so Rojo builds keep them. Procedural guns remain the fallback (attribute `Placeholder`) and still own the Muzzle/Optic attachments.
- 2026-12-17: Art is scaled to fit INSIDE the procedural bounding box (min of length/height ratio), top-aligned, after length-only matching made tall meshes fill the first-person view.
- 2026-12-17: Frostbite added as zone H at (-900, -150) west of Raven Airfield; Deadwater content lives in zone G (dam reservoir) rather than a new zone.
- 2026-12-17: Region bosses use new ids (TheStalker, TheScreamer, FrozenBeast, Leviathan) so the existing special zombies "Stalker"/"Screamer" stay unchanged. Abomination keeps its id; only its display name became "The Mutated Warlord" to avoid breaking saves/achievements.
- 2026-12-17: Blizzard counterplay is spatial (stand within 16 studs of a `HeatSource`-tagged burning barrel) to reward squad positioning; Chilled slow is applied through VitalsService.recalc so it stacks with other speed factors.
- 2026-12-17: docs/ORIGINAL_DESIGN.md (named as authoritative in the expansion request) does not exist and propmnt.md is gone; GAME_DESIGN/WORLD_DESIGN/STORY (seeded from it) are treated as the original design. Food/water are added as consumables with buffs/regen (GAME_DESIGN said no hunger in v1; the newer user request wins, but there is no starvation meter).
- 2026-12-17: Controls stay on UserInputService/ContextActionService behind InputController rather than migrating to the newer Input Action System now; the binding table is data so a later migration only touches InputController.
- 2026-12-17: Keyboard rebinding resolves conflicts by swapping keys (never leaves an action unbound). The Xbox layout is fixed and verified conflict-free by a spec. Escape can't be bound (Roblox menu), so Pause is P / Menu.
- 2026-12-17: Slot 4 = throwable, Slot 5 = healing item (the inventory has three weapon slots: primary, secondary, melee).
- 2026-12-17 (E2): Survival effects are attributes on the Player (Bleeding, Regen, StaminaRegenMult, Battery) owned by SurvivalService, so HUD, AI and other services read them without new remotes. Battery resets to 100% each life; items are session inventory as before.
- 2026-12-17 (E2): Item durability deferred; it only fits weapons, and a wear system would change every weapon's balance. Revisit in E12 balancing.
- 2026-12-17 (E2): Trading is one item per press, to players within Balance.survival.giveRange (10 studs), not a trade window, so it works with gamepad and touch and can't be used to duplicate items.
- 2026-12-17 (E3): Procedural item/gear models live in ReplicatedStorage/Shared/Models (not ServerStorage/ModelFactory) because both the server (worn gear, stall displays) and the client (ViewportFrame previews) build them. Still no asset ids.
- 2026-12-17 (E3): Sell-back pays Market.sellRatio (0.4) of the item price; config validation keeps it below 1 and a spec checks no item sells for its buy price, so buy/sell can't loop money. Weapons are not sold for credits (Workshop salvage to scrap already exists).
- 2026-12-17 (E3): Cosmetics are purely visual. The warehouse is the only persistent item storage; the backpack stays per-session (unchanged).
- 2026-12-17 (E4): Base upgrades stay per-player (profile.base), but the fort is one shared place: shared systems (turrets, siege barricade strength, siege warning time, comms intel) use the BEST tier among players present (Logic/Fort.sharedTier). Visual dressing on facilities is client-side and shows the viewer's own tiers.
- 2026-12-17 (E4): Gate Assault is opt-out by design only through timing (night, cooldown, needs someone in the fort); there is no permanent base damage — a breach ends the assault and lets survivors roam inside, which the safe-zone rules already handle.
- 2026-12-17 (E4): Sentry turrets are support, not a solution: their range stops short of the spawn band and their total DPS can't clear a wave alone (first values did; changed after playtest).
- 2026-12-17 (E4): Training rewards are XP/credits with a 10-minute cooldown per player so the course and drill can't be farmed; best times/scores are saved in profile.stats (courseBest, rangeBest).
- 2026-12-17 (E5): Roads run only through the gaps between region rectangles and stop at each region's edge, so no existing building or POI was moved; inside regions you drive on the existing streets/ground. Highways end at x ±900, so lots sit on the highway side of their spurs (a spec checks every bay faces asphalt).
- 2026-12-17 (E5): Only light vehicles (Config `parking = true`: Sedan, Pickup, Scout) can be called to roadside lots; armour, helicopters and planes still deploy only from the fort. Calling a vehicle recycles your previous one if it's empty (unchanged one-active-vehicle rule).
- 2026-12-17 (E5): Trunks are saved per vehicle *type* (profile.trunks[vehicleId]) rather than per vehicle instance, because vehicles are re-spawned on every deploy; owner-only access avoids squad theft disputes.
- 2026-12-17 (E5): Paint jobs are per vehicle type, bought once; switching between owned paints is free. Brake state is computed on the server from the driver's throttle against the chassis velocity and replicated as a model attribute, so every client sees the same brake lights.
- 2026-12-17 (E5+): The free test fleet is Studio-only by default (`Vehicles.testFleet.studioOnly`). Turn it off (`enabled = false`) before publishing, or set `studioOnly = false` only for a private test server; it gives free armour and aircraft.
- 2026-12-17 (E6a): Safe houses use a separate `InShelter` attribute instead of `InSafeZone`, because InSafeZone also completes "return to base" mission steps and unlocks base upgrades. InShelter is opted in only where it belongs: zombie targeting and fast-travel origin. Securing is per server session (not saved), like Ironworks power; reward once per player per house per session.
- 2026-12-17 (E6a): Doors are server-owned anchored panels tweened on a hinge. Zombies don't path through closed doors; whoever is pressed against one bashes it. A bashed door stays open 45 s so players can't instantly re-seal a building.
- 2026-12-17 (E6b): The design's metro "tunnels" are a cut-and-cover tunnel at street level rather than an underground level: the city sits on a single ground pad and digging under it would mean rebuilding Greywood. The harbor sits on a river in the gap between the city and the west link road (outside the zone rectangle), so no Greywood block was moved.
- 2026-12-17 (E7): Cold and toxic water live in a new EnvironmentService (not SurvivalService) to keep one responsibility per service; both feed a single "HazardSpeed" attribute that VitalsService multiplies into walk speed, so they stack with every other speed effect. Frostbite boss "Chilled" (BossService) is unchanged and separate.
- 2026-12-17 (E7): Deadwater stays inside zone G (as decided earlier): its new content is the Spillway Tunnel and Deadwater Marsh landmarks below the dam rather than a new region.
- 2026-12-17 (E7): Radar sweeps are intel only (toasts with counts), sent to players in Raven; no map markers yet (E9 squad HUD/world markers will be the place for that).
- 2026-12-17 (E8): A dead or downed whole squad fails the mission (solo: dying fails it); configurable via MissionRules.wipeFails. Retry is one click from the board, so failure is cheap.
- 2026-12-17 (E8): Escorts walk instead of the old "deliver" teleport-free objective for Kessler, the school survivor and Tanaka. Zombie AI still targets players only; escorts are hurt by zombies within 7 studs and lure idle ones, rather than adding NPC targeting to the AI (kept the AI unchanged and cheap).
- 2026-12-17 (E8): Replay cooldown is stored in the profile (story.replay) so it survives rejoining; replays pay 50% credits/XP and never give tokens, reputation or unlocks again (no farming of progression currency).
- 2026-12-17 (E8): The debrief is a non-blocking banner, not a full screen, so a result never covers the view in a fight.
- 2026-12-17 (E9): Death rules are one server-wide mode (workspace attribute DeathMode), not per player, so a squad plays under the same stakes. Public servers use the config default (Standard); only the private server owner (or Studio) may change it.
- 2026-12-17 (E9): The squad HUD reads replicated Humanoid health and the Downed/BleedUntil attributes; no new remotes. The old name-only squad tags were replaced by the richer markers.
- 2026-12-17 (E9): Hardcore drops carried consumables only (never weapons, attachments or currencies other than the credit share), and only the owner can recover them, to avoid griefing.
- 2026-12-17 (E10): All immersion is client-side and cosmetic (no gameplay effect, no remotes): wildlife cannot be shot and does not alert zombies; wind is visual only. Keeps the server budget untouched.
- 2026-12-17 (E10): Interior bulb states come from a position hash so every client sees the same building, and they follow the existing Substation power restore (new workspace attribute GridPower) for zones B and C. Building bulbs moved from the FlickerLight tag to InteriorLight; FlickerLight remains for fires/landmark lamps.
- 2026-12-17 (E10): No sound ids were invented. Footstep, door, wildlife and wind sounds are wired end-to-end but play nothing until ids ("rbxassetid://<your upload>") are pasted into Config/Audio.
- 2026-12-17 (E11): Black Ledger fairness rules: always a visible red-laser windup (>= 0.5 s) before a burst, a burst can never kill a full-health player, rests between bursts, no shots at downed players, and the gate walls are real cover (turrets sit on the roof edge, so hugging the wall is a dead zone). Turret damage was tuned in Studio from 8 to 6 and rest from 1.6 to 2 s after two turrets took a standing player to 8 HP in 6 s.
- 2026-12-17 (E11): Endgame rewards are cosmetics flagged `award = true` in Config/Market (price 0, never offered until owned) rather than a new item type, so they reuse the Outfitter wear flow and saved profile.owned.cosmetics.
- 2026-12-17 (E11): Collectible targets in the design (40 audio logs, 60 documents, 25 dog tags) are only partly met. Dog tags reach 25 and beacons 12; documents (38) and logs (30) were capped to what could be written as real story text rather than filler. Logged in KNOWN_ISSUES.
- 2026-12-17 (E11): Grenade/launcher explosions now set info.explosive (Items.explode). This also makes grenades fully effective against mission nests, which was the design intent of the existing `heavy` check.
- 2026-12-18 (E12): The main menu is client-only presentation over a live server: the player stands in the Fort safe zone while it is open, and Deploy just closes it. No "lobby" server state was added.
- 2026-12-18 (E12): UI scaling uses UIScale only on pixel-sized top-level widgets (scaled about their anchor) plus "virtual roots" (screen fraction / scale) for screens; scale-sized full-screen frames are never scaled, so nothing overflows. Touch buttons opt out to keep finger-sized targets.
- 2026-12-18 (E12): The HUD is not mirrored in Arabic (health left, ammo right, as in most RTL shooters); text alignment, rows, progress fills, the squad panel and screens are. Fixed alignments must say `rtl-ok` (enforced by tools/static_check.py).
- 2026-12-18 (E12): Perf numbers came from LibMP captures in a solo Studio playtest (client and server in one process, editor overhead included), so they rank costs rather than predict device frame times. The C key stays on Barracks (existing binding); the Operator screen uses O.
- 2026-12-18 (E12): StyLua was run on the whole src tree once during this phase (formatting only, no behaviour change; the project's own stylua config).
- 2026-12-18 (E13): No phase after E12 was planned. E13 was chosen from the unchecked Definition-of-Done items "server authoritative and exploit-tested; data never lost" because they gate any release.
- 2026-12-18 (E13): The test fleet setting (`studioOnly = false`) was left as found, because it may be intentional for a private test server; the release check reports it as a BLOCKER instead of changing it silently.
- 2026-12-18 (E13): A save the server refuses (too large / unencodable) keeps the last good save rather than a truncated one. A transient DataStore error only logs (the next autosave retries); a lost lock stops writing for that session and shows the badge.
- 2026-12-18 (E13): Remote argument checks must bound every number (`V.userId`, `V.time`, explicit ranges). Hardening.spec enforces it by poisoning each argument of every check.
- 2026-12-18 (E14): The owner asked for a free car and tank for every player, so the Vehicle Testing Yard (Config.Vehicles.testYard) is live on purpose, limited to one Sedan or Cobra per player with a cooldown. The older testFleet (any test vehicle, anywhere, incl. jets) stays a Studio/admin aid and is still a release blocker while studioOnly = false.
- 2026-12-18 (E14): Map orientation: north = +Z (the world design names), drawn as a true top-down view, so east = -X. The compass was changed to match (it called -Z north) and the old full map was mirrored east-west.
- 2026-12-18 (E14): The minimap clips roads to its circle in code and hides markers beyond the rim, because CanvasGroup did not clip its children in Studio (uncomposited fallback). On PC the mouse is locked during play, so the full map opens with M; tapping the minimap works on touch.
- 2026-12-18 (E14): The owner's reference screenshot is from a commercial game; only the generic low-ready hold (gun low-right, muzzle toward the crosshair, two gloved hands, sleeves from the bottom corners) was used, with our own procedural arms and fictional guns.
- 2026-12-18 (E14): Controllers open the full map from Start > Map: every controller button is already bound (Select opens the inventory).
- 2026-12-18 (E14b): The first-person hip pose is solved per gun from two screen points (barrel line start low-right, muzzle near the crosshair) and a grip depth, instead of fixed offsets: guns of very different shapes (stubby SMG, long sniper, pistol) all land in the same place on screen. Screen rays use the player's base FOV, not the live camera FOV.
- 2026-12-18 (E14b): First-person guns drop their generated light-grey textures for a dark gunmetal Metal finish (Roblox does not tint a textured MeshPart). Third-person guns keep the texture. Config/Viewmodel look.gunFinish switches it back.
- 2026-12-18 (E14b): The owner asked for a free helicopter and plane too. They spawn where they can fly from (Fort helipad / Raven Airfield runway), not in the yard, from kiosks in the Testing Yard; same one-vehicle-per-player and cooldown rules as the car and tank.
- 2026-12-18 (E14b): Raven Airfield wrecks moved off the runway (set dressing only; they made the runway unusable).
- 2026-12-18 (E15): "40 weapons" means 10 each of pistol, sniper, shotgun and assault rifle (military). The old guns count toward the totals; 27 new fictional ones fill each class to 10. The new guns reuse the 9 existing weapon art meshes by family, with a colour finish, instead of inventing asset ids. Display names avoid real calibres and models; ids stay stable (names can change).
- 2026-12-18 (E15): Test tools use the existing Admin remote and permission check (Studio or Balance.adminIds), so the panel and chat commands give players no new powers. The place still uses legacy chat, so chat commands are parsed on the server (Player.Chatted) there and by TextChatCommands on the client when TextChatService is on; never both.
- 2026-12-18 (E15): "Worlds" for players = zones numbered in story order (Fort = hub, Greywood 1, Raven 2, Ironworks 3, Blackpine 4, Frostbite 5, AEGIS 6, Lakeside Dam 7, Ashfall Quarry 8). Stored as Config.Zones[*].world; used by the guide, the Test panel and specs.
- 2026-12-18 (E15): The new world is a side region (zone I) with its own boss chain gated after The Choir, not a new main chapter, so the existing story and ending stay unchanged.
- 2026-12-18 (E15b): Walk keys are rebindable through our own Controls table (CameraController reads them each frame) instead of the Input Action System: the place still uses the default PlayerModule movement and LegacyChatService, so a full IAS migration is a separate phase.
- 2026-12-18 (E15b): Sounds are original and synthesized by tools/sfx/gen_sfx.py. Creator Store search returned only user uploads, many labelled as ripped from commercial games, so none were used. Uploading the WAVs is a publish step left to the owner (docs/MANUAL_STEPS.md).
- 2026-12-18 (E15b): Zombies are immune inside safe zones (CombatService immuneInSafe) by design; kill tests must be run outside the Fort.
- 2026-12-18 (E15b): Key codes are QWERTY positions in Roblox. Layout presets only move keys chosen for their letter (Map = M → Semicolon on AZERTY); positional keys (WASD, Q, Z) stay. Labels come from UserInputService:GetStringForKeyCode.
- 2026-12-18 (E15b): The intro "video" is an in-engine film (camera moves + text cards), not a video file: no video asset can be made or uploaded here, and the in-engine film updates with the world and the player's keys.
- 2026-12-18 (E15b): The zombie showcase is a closed room far outside the play area (0, 400, -2600), streamed persistently, with inert specimens (root anchored, limbs posed by their joints, no AI, no collisions).
- 2026-12-18 (E15b): A tank driver alone works the turret (server rule `canGun`: Gunner, or Driver while the gunner seat
  is empty). Aircraft use separate forward-firing pilot weapons instead, so the HORNET door gun stays a Gunner job.
- 2026-12-18 (E15b): Pilot / hull gun shots send the crosshair's world point, not a direction: client and server turret
  poses differ by a few studs, and a client-made direction missed on the server.
- 2026-12-18 (E15b): Vehicle-weapon and run-over kills are paid in VehicleService (Combat.Killed, weapon "veh_*" or
  "crush"), not WeaponService, which only pays on-foot kills.
- 2026-12-18 (E15b): "More realistic world" = lighting (reflections, soft shadows, clouds, sun rays) plus procedural
  dressing built from existing kit pieces; no meshes or uploaded assets. Dressing is placed only where a downward ray
  hits open ground or street-level pavement with no solid part within the item's clearance.
- 2026-12-18 (E15b): Voices are Windows text-to-speech (the only voice source on this machine; no actors, no downloaded
  voice packs) given character by processing. They are packed into a few long sheets per language and played as
  slices (Sound.PlaybackRegion) to stay well inside Roblox's monthly audio-upload limit.
- 2026-12-18 (E15b): The owner allowed Claude to upload the game's own audio files (original SFX + voice sheets) to
  their account as an exception to the no-publish rule, for these audio files only.
- 2026-12-18 (E16): "Add funny things from other games" = genre mechanics only (kill streak callouts, power-up drops, a
  loot runner that flees, exploding barrels, silly hats), all with this game's own names, colours and procedural look.
  No other game's names, art, sounds or announcer lines.
- 2026-12-18 (E16): "Make the map complete" = fill the gaps between the region rectangles with countryside sites and
  forests, and give the world an edge that fits the story (the QZ-7 quarantine wall around the outbreak zone) with
  mountains behind it, instead of extending the playable area.
- 2026-12-18 (E16): Fuel barrels hurt players (realism, friendly fire) but not inside safe zones; airstrike bombs from
  the power-up never hurt players (a reward should not punish the squad).
- 2026-12-18 (E16): Story scenes make the player invulnerable while they play (the camera is taken away), and arrival
  scenes wait for a calm moment on foot instead of interrupting driving or a fight.
- 2026-12-18 (E16): New voice lines go into new sheets (`gen_voices.py --append`) so already uploaded sheets and their
  ids never change; a full re-pack would shift every offset and break the uploaded audio.
- 2026-12-18 (E17): Audio moved to the Audio API (Roblox's recommended system; `Sound` gets no new features). The game
  keeps its own original sounds. The roadmap item "licensed Creator Store sounds" is dropped: the E15b check found
  that the store's results were user uploads, many labelled as ripped from commercial games, so their licence
  can't be verified.
- 2026-12-18 (E17): We use our own AudioListener and AudioInteractionGroup "Echo" (Config/Audio.mixer.group) instead
  of SoundService.DefaultListenerLocation, so a listener the engine creates (for example if voice chat is enabled
  later) can't double our sounds.
- 2026-12-18 (E17): Shell shock and the low-health muffle use a treble/mid cut on the world bus only. Music, voices
  and UI stay clear, so radio lines and menus can always be heard.
- 2026-12-18 (E18): Fort residents are client-side presentation, like the base-upgrade dressing: no server cost, no
  network traffic, and they can't be hurt or block anyone (no collision, no raycast hits). Co-op players each see
  their own residents, so their positions can differ between players; routines and the day / night / siege state
  are the same for everyone.
- 2026-12-18 (E18): Routes come from a walk grid scanned from the built Fort at start, not hand-placed waypoints, so
  changes to the Fort layout or decor don't break them.
- 2026-12-20 (E20): Worlds without a map (8–10, 12–20) are played in a themed Proving Ground arena instead of
  waiting for 12 new regions. The open worlds keep their regions: world 1 B, 2 C, 3 D, 4 E, 5 H, 6 G, 7 F, 11 I.
- 2026-12-20 (E20): The eight region bosses stay the final bosses of their worlds; 12 new bosses close the others.
  The Fort keeps the base archetypes; the Mimic stays a story type.
- 2026-12-20 (E20): The vehicle table is "per hit on a 1000 HP hull". Real damage scales with the hull, class and
  35% of the hull's armour, so a Cobra takes 12.1 instead of 15 from an Iron Brute.
- 2026-12-20 (E20): Creature bodies were made with Roblox Studio's generate_mesh, because ForgeGUI 3D needs a paid
  plan and there is no Blender. Bodies are shared between similar creatures of different worlds; signature
  creatures and bosses have their own.
- 2026-12-20 (E21): Worlds 8–10 get open regions as a fourth row north of the map (J, K, L) rather than squeezing
  them between existing regions. The row is reached by one west link: an east link would cut through the cemetery.
- 2026-12-20 (E21): The Underground Metro is built "cut and cover" at street level (roofed tunnels), not as a real
  underground level: the AI, streaming and map all assume one ground plane.
- 2026-12-20 (E21): Worlds 8–10 keep their Proving Ground trial too; it is the quick way to replay a boss.
- 2026-12-20 (E22): Vehicle ammunition is bought with credits (per round by ammo type) rather than only loaded from
  the player's own ammo, so armour and aircraft have a running cost but never need a separate inventory.
- 2026-12-20 (E22): Mouse flight is the default for planes; the classic stick keys stay as Beginner / Normal / Expert.
- 2026-12-20 (E22): Gamepad UI selection is used only when the last input was a gamepad.
- 2026-12-21 (E23): The final access rule wins over "cars and tanks stay in their world": every method (walk, car,
  tank, helicopter, plane, teleport) may enter any **unlocked** world, and nothing may enter a locked one. The server
  checks positions, so no client trick (vehicle, fling, teleport exploit) can bypass it.
- 2026-12-21 (E23): Teleport ("controlled travel points") works at the Fort and at captured outposts from the start,
  and from anywhere after 10 worlds are unlocked (the "expanded travel" milestone of the brief).
- 2026-12-21 (E23): Missions were re-ordered into world order (levels and requirements in Config/Missions), so the
  mission chain and the world chain can never disagree. Old saves are settled on join and never lose progress.
- 2026-12-21 (E23): Weapons are spread over the 20 worlds by level then price (free starters in world 1), so every
  world brings 2–3 new weapons; attachments over worlds 1–9. Gear of a locked world is refused before the level check.
- 2026-12-21 (E23): Preparation is encouraged with warnings (level, spare magazines), never a hard block.
- 2026-12-21 (E24): "Make the videos like a real film" is done in the engine (camera, actors, effects, grade, music,
  subtitles) rather than video files: Roblox video needs uploaded, moderated assets, and in-engine films use the real
  world, run on every device and stay translatable (en/ar/fr).
- 2026-12-21 (E24): The chapter film replaces the E16 arrival scene for worlds with a region (it includes its shots), so
  a player sees one film per world, not two.
- 2026-12-21 (E24): When no mission runs, the guide points at the campaign's next step, so a player always knows what
  to do next; an active side mission takes over the guide while it runs.
- 2026-12-21 (E25): "Every boss unique" is done with each boss's own weak points, break effects and hint on top of
  its existing ability plan (E20), rather than 21 new rigs: the bodies and abilities were already distinct; what was
  missing was a different way to beat each one.
- 2026-12-21 (E25): Weak points follow the bullet's line (not where it first touched the body), so a core inside the
  body or above the head is a fair target. Only bullet weapons break them, which keeps the "aim for it" skill.
- 2026-12-21 (E25): The final boss is The Origin (world 20, already the world's boss in Config/Ecosystems). Its shield
  makes the cores the main goal of the fight.
- 2026-12-21 (E25): Easter eggs are small, harmless joke objects (one per world) with a modest reward each and a big one
  for all 20, so finding them is worth it without being required for the campaign.
- 2026-12-21 (E26): Sky Island (world 14) sits outside the wall at 520 studs, east of the map, so no ground region
  will ever be built under it and its arrival is clear. It is reached by a sky lift (a ground station inside the wall)
  or by teleport; flying vehicles can also reach it. The lift checks world access like every other way in.
- 2026-12-21 (E26): Heights are measured from the region under you: flying ceilings, zombie flyers and the boss fall
  guard all use the island's altitude when over it, so the rest of the game did not need a "sky" special case.
- 2026-12-21 (E26): Falling off the island puts the player back on the landing pad instead of killing them (it is
  easy to step off in a fight); falling infected are removed so they don't pile up on the ground below.
- 2026-12-21 (E26): The middle spot north of the map (x 0, z 3500) is kept free for world 15.
- 2026-12-21 (E27): Kill drops are a separate, common system next to the rare E16 power-ups: they feed the normal
  economy (a few rounds, a little cash) while power-ups stay exciting. Ammo is decided when you take it (for the gun
  you hold), so a drop is never the wrong calibre; a drop you can't use stays for a squadmate.
- 2026-12-21 (E27): New weapon meshes went to the weapons whose silhouette differs most from their family's shared
  mesh (revolvers, machine pistol, double barrel, bullpup, battle rifle, carbine, suppressed and anti-materiel
  snipers); the rest keep their family mesh with a colour finish.
- 2026-12-21 (E28): World 15 takes the reserved middle of the fifth row; worlds 16–17 open a sixth row further
  north (the wall moved again), and the middle of that row is kept for world 18, so the map keeps growing north in
  rows of three, as the campaign does.
- 2026-12-21 (E28): Saltmere's flood is a see-through sheet with no collision: wading reads as "sunken" without
  inventing a swimming system; the boss brings world 17's tide hazard.
- 2026-12-21 (E28): Building names must be unique across the whole map (mission targets and secrets find places by
  name); E28's first names ControlRoom, PumpHouse, MessHall and AdminBlock already existed and were renamed.
- 2026-12-21 (E29): The user chose "the game ends at world 18". `Campaign.finalWorld` and `Campaign.finalBoss` drive
  the world list, progression, `/worlds`, the films and travel; worlds 19–20 are switched off, not deleted, so turning
  them back on is a config change. Eclipse stays world 18's region boss before The Origin.
- 2026-12-21 (E29): The eggs of worlds 19–20 (keycard, crown) moved into world 18 so all 20 eggs stay findable; the
  crown, the last egg, is inside the Origin Spire.
- 2026-12-21 (E30a): "The same boss in every world": the data and art were already one per boss (own meshes and
  textures), but the textures arrived late and the bosses showed white. Fixed by preloading the art and giving
  every boss a colour, glow, boss bar colour and entrance film (Config/BossLook), not by new models.
- 2026-12-21 (E30a): Egg films are built from the existing film system (cards + camera shots + effects), not a video
  file: Roblox can't play a generated video file without uploading it, and these films stay in en/ar/fr.
- 2026-12-21 (E30): Snipers get a `builtinOptic` (bolt guns 8x, others 4x) instead of a free attachment; fitting
  another optic replaces it. The scope view starts when the aim zoom is 2x or more.
- 2026-12-21 (E30): Dropped guns: you can drop any weapon in your hands, but owned guns stay owned (only the slot
  empties); a picked-up gun you don't own is session-only so dropping can't be used to give away saved items.
- 2026-12-21 (E31): Stamina is switched off (`Balance.staminaEnabled = false`) as the user asked; the code stays so
  it can come back. The water item's stamina effect no longer matters.
- 2026-12-21 (E31): Travel is allowed from anywhere (`travel.expandedAt = 1`), but only to unlocked worlds; on foot,
  by vehicle and by teleport the server refuses locked worlds as before.
- 2026-12-21 (E33): Party progression: a party launches into the highest world all members unlocked
  (`Logic/Party.commonWorld`). Each player keeps their own save; nobody unlocks a world by joining a friend.
- 2026-12-21 (E33): PartyService has no boot dependencies (`Deps = {}`) and reads WorldProgressionService at run time
  (`LazyDeps`) to break a boot cycle.
- 2026-12-21 (E34): Test vehicles are Studio-only (release blocker); the testYard free vehicles stay on for now:
  the user asked for free test vehicles. Switch off before release if not wanted.
- 2026-12-21 (E35): The user asked earlier to remove the tutorial; it stays off. The Guide is a page you open
  yourself (and one short hint), not a forced tutorial.
- 2026-12-21 (E35): The game keeps the name TASK FORCE ECHO until the user picks one of the names in docs/BRANDING.md.
- 2026-12-21 (E36): The owner chose the name "18 Worlds: Zombie Siege". It is shown the same in en / ar / fr (a brand
  name, and it matches the Roblox page). "Task Force Echo" stays as the squad's name in the story; code names,
  logs and CLAUDE.md keep TASK FORCE ECHO. The Roblox experience name itself is changed by the owner in the
  Creator Dashboard (not done by me).
- 2026-12-21 (E37): Weapon slots are not tied to gun type any more for buying and equipping (pick-ups already worked
  like this): the owner asked that new guns fill empty slots and nothing is replaced until they drop it.
- 2026-12-21 (E38): For release the free testYard vehicles are Studio-only. The owner asked for them to test; on
  a public server they would give every player a free tank and jet on day one. One flag reopens it.
- 2026-12-21 (E39): Level cap 70 and XP curve x1.09. The cap of 60 made world 17–18 missions (levels 61–65)
  impossible; at x1.12 the late worlds needed about 1M XP more than the main missions give. Now the main missions
  alone reach each world's level (unit test). Early levels barely change (level 8: 1,104 XP instead of 1,207).
- 2026-12-21 (E40): "Teammate" for revive and rejoin = your party; with no party, anyone on the server (this is a
  co-op server; strangers could already revive you before).
- 2026-12-21 (E40): Rejoin is offered for 10 minutes after giving up and only once it succeeds; a refused attempt
  keeps the offer. "Restricted": the teammate is dead, downed, in a trial, in a film, or in a world you have not
  unlocked. A boss fight is allowed (the user asked) and preferred.
- 2026-12-21 (E40): "Give up" asks for a second press within 3 s. Seen in Studio: the test tool's gamepad presses
  the focused button, so a single stray press could send a player home.
- 2026-12-21 (E40): A party that is all downed fails its mission after 4 s as before (MissionRules), even when a
  stranger on the server could still revive them.
- 2026-12-21 (E41): Crates replace the old R refill. R at a garage pad only repairs and R in the field no longer
  takes vehicle ammo from your reserve; two flags in Config/Supplies.carry restore the old behaviour.
- 2026-12-21 (E41): Crates are saved in the profile (bought with credits, so losing them on leaving would feel like
  lost money). The open crate keeps what is left in it.
- 2026-12-21 (E41): The Refuel / Reload prompt uses the Reload key (R / ButtonX), not Interact: with Interact it lost
  to the vehicle's Enter prompt (one prompt per key).
- 2026-12-21 (E41): A squad wipe no longer fails a mission (owner: "when I die or the team dies the mission must not
  fail, just come back and finish"). Replaces the E40 line "a party that is all downed fails its mission after 4 s".
  The time limit still applies but stops while everyone is down, +3 min per wipe.
- 2026-12-21 (E42): "I can't carry without buying the ammo and the vehicle" read as a rule to enforce: crates are
  bought (already) and only go into a bought vehicle of yours or your squad. Test drives and free vehicles refuse.
- 2026-12-21 (E42): "Remove the night / the night takes too long": nights kept (night-only content exists) but
  shortened to 3 minutes and made lighter. A full removal is one number (Balance.nightLengthMinutes).
- 2026-12-21 (E42): One checkpoint per world, next to the world's first mission place. Using it saves at once.
  "Start where I saved" happens on joining; a death in the same world also respawns there (when the death rules give
  no safe house). Missions keep their own objective checkpoint (E41).
- 2026-12-21 (E42): Defend points inside the Fort: wave zombies can be shot there, but players in the Fort stay
  protected (the Fort safe zone rule). The zombies hit the point (stopping the timer) instead.
- 2026-12-21 (E43): "Bigger world" on the first two maps is built **underground**: Greywood's city grid already fills
  ~630 of the 700-stud zone, so new caves/villas/ruins/jungle/bunkers/ravines/camps go in a region below each map.
- 2026-12-21 (E43): Depth 240 studs: the zombie spawner picks spawn points 55–170 studs from a player, so surface
  players never pull underground spawns and the other way round.
- 2026-12-21 (E43): Entrances move you with a short stair "travel" (like a door into a basement), not a drivable ramp:
  no vehicles underground. Way up takes you to the nearest open entrance of the region.
- 2026-12-21 (E43): Secret entrances are hidden from the map and counted in the profile (`story.passages`), rewarded
  once each (credits/XP in Config/Underworld).
- 2026-12-21 (E43): Pilot on worlds 1–2 only, as asked; the other 16 maps wait for the playtest.
- 2026-12-21 (E44): Phase 4 items that already existed were kept, not rebuilt: the gold objective beam (E15), guide
  line, edge arrow and map/minimap target; the chain of missions per world ending in the boss (E23), its boss gate
  (`bossReady`) and squad sharing. Phase 4 adds the red boss stage, the beam setting, width by distance, a test for
  the order, and the missing piece: mini-bosses in the open world (their spawn weight is 0, so before E44 they only
  appeared in Proving Ground trials).
- 2026-12-21 (E44): Mini-bosses live in fixed **lairs** (not random spawns) so players can find, plan for and return
  to them; lairs are placed on places no mission uses so they never block an objective.
- 2026-12-21 (E44): "Beam toggleable": a separate Objective beam setting, because Sky beams (E23) already turns off
  the other coloured beams and players may want one without the other.
- 2026-12-22 (E45): The phone layout switches on UserInputService.PreferredInput == Touch (Roblox's recommended
  signal) instead of "TouchEnabled and not KeyboardEnabled", and follows changes live. On phones the top-right menu
  column is replaced by a row of 4 (Menu, Map, Bag, Missions); Profile, Squad, Settings and How to play are reached
  from Menu.
- 2026-12-23 (E46): Owner chose "everyone, no limits" for the TEST button: any player can spawn any vehicle and hold
  any weapon anywhere, for free, on live servers. This reverses E34/E38 (free fleet and yard Studio-only) for the
  panel only; testFleet / testYard stay studioOnly. Limits kept on purpose: only weapon / vehicle / ammo commands are
  public (Config/PublicTest), each with a server cooldown; a held test weapon is not added to the saved inventory;
  one test vehicle per player (the previous one is removed); money, XP, god mode, own-all, teleports and missions
  stay admin / Studio. To close it again: Config/PublicTest.enabled = false.
- 2026-12-23 (E46): Phone look: touches that start on the left 40% of the screen (the Roblox thumbstick side) never
  turn the camera (Interface.touch.lookStartX = 0.4).
- 2026-12-24 (E47): "real 3D models" = meshes made with Studio's generate_mesh (owned by the Studio account). The part
  vehicle stays underneath as the working machine (seats, joints, physics), so handling and balance are unchanged.
- 2026-12-24 (E47): "double charge from the gun" was read as the gun reloading twice.
- 2026-12-24 (E47): Tint is done with SpecialMesh.VertexColor (Shared/Util/MeshTint), not SurfaceAppearance (E20 rate
  limits). Model:ScaleTo does not scale it: call MeshTint.refit afterwards.
- 2026-12-24 (E47): Planes keep the part-built folding gear and the ATLAS its four spinning propellers on top of the
  mesh, so Vehicles.spec stays exactly as it was (owner: never remove or loosen a test). Large set pieces are only
  placed on open ground, never on roads or runways.
- 2026-12-24 (E48): Vehicle ammo and the flashlight battery are endless through switches (Config/Vehicles.gunnery.endless,
  Config/Balance.flashlight.endless). Magazines still reload; the rearm service and battery rules stay for when the
  switches are off.
- 2026-12-24 (E48): Horror places are Underworld-style regions built from one layout (mirrored or turned per world) and
  18 dressings. They live in Config/Horror, not Config/Underworld, because Underworld43.spec fixes that list to 2.
- 2026-12-24 (E48): Horror bosses are tier "miniboss": they do not count for the world order or the boss films.
- 2026-12-24 (E48): Walking into a horror place starts its mission even below its advised level: the gate only opens in
  an unlocked world, and nobody should be down there without a guide.
- 2026-12-24 (E48): Voices: the engine's speech fills in for missing recordings. Limit: 1 + 6 x players lines a minute
  per server; past it a line is subtitle-only.
- 2026-12-24 (E48): "Devils" are original designs (imps, shades, a red devil), without religious text or symbols.
- 2026-12-24 (E49): "bosses have tank to kill them" was read as bosses that need a tank to be killed.
- 2026-12-24 (E49): Tank names are historic, as the owner asked; every number is fictional.
- 2026-12-24 (E49): World 14 floats in the sky and has no ground for tanks, so it has no giant.
- 2026-12-24 (E50): Hills are Roblox terrain laid over the old flat tiles, so every mission place, road and door keeps its
  height. The ground under a building stays 0.3 studs below the floor.
- 2026-12-24 (E51): Survivors cannot die (they go down for a while), so nobody loses the help they walked for.
- 2026-12-24 (E51): Only two members of a gang aim at the same player at a time; the others fire near. A whole gang aiming
  killed a fresh player in under 4 seconds.
- 2026-12-24 (E51): World 14 has a gang, nests and a haven but no "No One Left Behind" mission (the missions take their
  level from the tank hunts, and world 14 has none).
- 2026-12-24 (E52): Cars and tanks get extra force against slopes under throttle (`drive.climb`). Real slope physics made the
  new hills feel like a broken engine.
- 2026-12-24 (E53): A tube shotgun's reload time now depends on the missing shells (0.42 s each). A full tube is slower than
  the old 0.55 s for everything, topping up one shell is quick.
- 2026-12-24 (E53): The sleeve is a second, reversed copy of the arm mesh, because generated sleeves came out as jackets.
- 2026-12-24 (E54): "Videos with manga characters" are animated manga pages drawn by the game itself. Roblox videos need a
  separate upload and review, cannot be translated and cannot be skipped line by line.
- 2026-12-24 (E54): The drawings are made from photos of our own 3D models, so the story shows the same people as the game
  and copies nobody's characters.
- 2026-12-24 (E54): `DataService.Loaded` and `PlayerService.Ready` replay for services that connect later, instead of making
  every service check for players who are already there.
- 2026-12-24 (E55): Boss animation is computed on each client from the warning the server already sends. Uploaded animations
  would need one asset per boss and attack and could not follow the length of a warning.
- 2026-12-24 (E55): The twelve bosses with a death of their own (Config/Ecosystems `death`) keep it.
- 2026-12-24 (E56): Everyone has the goggles from the start, like the lamp. The horror places are too dark to sell sight.
- 2026-12-24 (E56): The flare is on B, not V: older tests expect V to be free for the player's own bindings.
- 2026-12-24 (E57): Joints are made at run time, not uploaded. Publishing meshes with bones needs the Studio permission
  asset:write, which the owner has not given. If a mesh cannot be read the body stays stiff, as before.
- 2026-12-24 (E57): Drowned Bride, Fallen Seraph and Night Shade stay stiff (robes and a statue); the Hollow Reaper keeps
  straight arms because his scythe is part of the arm mesh.
- 2026-12-24 (E58): Limb damage counts on top of normal damage and never replaces it, so no gun became weaker.
- 2026-12-24 (E58): A pretender gives 0.7 s before it gets up and 1.25 s while it does: enough to step back or shoot.
- 2026-12-24 (E58): Wire lets bullets through, but not sight or claws, so nobody is hit through a fence.
- 2026-12-24 (E59): One enemy per player. A second killer is not remembered while the first one lives.
- 2026-12-24 (E59): The enemy does not follow into the Fort, horror places or caverns. It gives up after 25 s and returns.
- 2026-12-24 (E59): What gets up again pays 40%, so killing twice is never better than a shot in the head.
- 2026-12-24 (E59): The red moon is a glowing ball far away, not a sky picture: no asset had to be uploaded.
- 2026-12-24 (E60): Crowd cost is measured in milliseconds of script per frame, not in fps: Studio in the background is
  slowed down by Windows, so its fps says little.
- 2026-12-24 (E60): Physics steps stay as they are. A coarser step would save time but change how the vehicles drive.
- 2026-12-24 (E61): Fixed plots instead of free placement: residents, vehicles and assaults keep their ways, and a phone
  or gamepad needs no placing cursor.
- 2026-12-24 (E61): The Fort is shared, buildings belong to players. A plot shows the building of the player who has been
  here longest and has one there; when they leave, the next one's appears. Nobody loses a building to another player.
- 2026-12-24 (E61): Taking down returns 35%, less than a rebuild costs (40%), so building and tearing down earns nothing.
- 2026-12-24 (E61): Assaults grow with the base (8% per level of each field structure, at most +120%). Otherwise six
  structures of level 2 cleared two waves while the player stood still.
- 2026-12-24 (E62): The card replaces the old objective line and the guide line at the top. Three texts that said the same
  thing hid the view and did not help.
- 2026-12-24 (E62): The arrows search a way only 130 studs ahead and at most every 2.2 seconds. A whole way across a world
  costs too much and changes anyway.
- 2026-12-24 (E63): The wishing well takes no credits and no tokens. Paying for a random result is gambling, and Roblox has
  rules for it; free wishes are just as much fun.
- 2026-12-24 (E63): The carousel of world 1 stands in the fields outside the city, because the city has no free ground.
- 2026-12-24 (E63): The first win of each surprise pays most, so visiting all worlds is worth more than repeating one.
- 2026-12-24 (E63): While a surprise runs its panel takes the place of the mission card. Two cards at once were too much.
- 2026-12-24 (E63): The hammer's blow reaches 13 studs and hurts players only within 7. Played alone, the infected gather
  around the player, so its text says where to stand: between the lever and the plate.
- 2026-12-24 (E64): The free shop lends, it does not give: nothing taken in test mode is saved, so real progress and the leaderboards stay honest.
- 2026-12-24 (E64): The owner of a published game counts as admin there (PublicTest.ownerIsAdmin).
- 2026-12-24 (E65): World 4 has its fourth flag at the surprise, because the horror gate stands beside the first flag.
- 2026-12-25 (E66): The old, hard numbers stay in their configs; Balance.ease multiplies them in one place. The old locked campaign is still there: Campaign.openWorlds = false.
- 2026-12-25 (E66): Missions of one world keep their order, because each tells the next part of its story.
- 2026-12-25 (E67): The new lands belong to the zone of their world (music, weather, creatures), so nothing had to be made twice.
- 2026-12-25 (E67): The mountains are meshes now; the old wedges looked like tents from the higher ground.
- 2026-12-25 (E68): Players stand freely in the balloon's basket (no seat), so they can shoot from it, and also jump out.
- 2026-12-25 (E69): The parachute needs no key, so it works on a phone and nobody forgets it.
- 2026-12-25 (E69): The race counts one kind of medal but separate best times on foot and with a car; entering a car once makes it a car race.
- 2026-12-25 (E70): Grass in patches instead of no grass: the meadows keep their look and cost half.
- 2026-12-25 (E71): The rider keeps their own character and the animal hangs under it (longer legs, other speed). Walking controls, shooting, the phone stick and the movement check work unchanged; no vehicle physics.
- 2026-12-25 (E71): Legs are separate meshes turned by each client, not a skeleton: nothing to upload, and no mesh with bones to publish.
- 2026-12-25 (E71): The Explorer's Book keeps its eight stamps; animals and survivors have their own collections.
- 2026-12-25 (E72): Letters go seven worlds further (18 worlds, one letter each), so every survivor gets exactly one and players see worlds out of order.

- 2026-12-25 (H0): The request speaks of 40 worlds, the project has 18. They stay as they are; chapters are added on top.
- 2026-12-25 (H0): Two finished chapters instead of many started ones, as the request prefers.
- 2026-12-25 (H1): Levels are meshes made in memory. The folder for uploads was not approved by the owner, and that is theirs to decide.
- 2026-12-25 (H1): Shadows are baked into vertex colours: they cost nothing on a phone and need no textures.
- 2026-12-25 (H3): Slot 1 uses the old key, so everybody keeps their progress.
- 2026-12-25 (H5): The host's save is the story. Friends take home their own reward, never story progress.
- 2026-12-25 (H6): First person stays the default; third person is a choice of each player.
- 2026-12-25 (H8): Chapter 2 is another place of world 1 (the hospital on the hill), because the story goes on the same night.
- 2026-12-25 (H8): The hospital uses its own green sign with an H. The red cross is a protected emblem.
- 2026-12-25 (H9): The three wheels are one row in `use` with `dials = true`, so the old test "every goal is given by something" holds unchanged.
- 2026-12-25 (H9): The horn he sings through is chosen by the server and shown by light, rings and sound, never by sound alone.
- 2026-12-25 (H9): The Cantor's health was doubled after the first test fight, which was over in two pauses of his song.
- 2026-12-25 (H9): Dodge is crouch while running, because it works on every device; L is the spare key. V stays free: old tests use it as the free key.
