# KNOWN ISSUES

- **PLACEHOLDER art everywhere.** All models are procedural blocky ModelFactory output. Weapon viewmodels are visibly crude (see AUDIT screenshot). Real meshes need `Config/Assets.luau` IDs; none exist yet (no IDs are invented).
- **Weapon/vehicle realism is silhouette-level only**; fictional names, fictional stats.
- **Fixed-wing (ATLAS cargo, SPARROW jet) are code-complete but NOT yet flown in Studio** (Rojo sync was not connected when they were written). Neither carries a weapon. Planes spawn on the Raven Airfield runway only; flight model constants are untuned.
- **Gamepad** bindings exist in InputController/VehicleController but are untested on hardware.
- **DataStore** unavailable until the place is published; profiles are temporary in Studio.
- **Audio PLACEHOLDER:** every slot in Config/Audio is still an empty id, so the game is silent. Original synthesized files for every slot exist in `assets/audio` (tools/sfx/gen_sfx.py); they must be uploaded by the owner and the ids pasted (docs/MANUAL_STEPS.md). The synthesized sounds are simple (noise/oscillator), good enough to play with, not studio-recorded quality. `weapons/melee_hit.wav` is generated but no code plays it yet. The F7 overlay counts empty slots.
- **Unresolved engine warning:** `ContentId rbxassetid://203785492 ... Asset type does not match` (6x, not referenced by repo).
- **Source files must be UTF-8 (no BOM), LF.** Never write source with PowerShell 5 `>`; run `python tools/check_utf8.py`. OneDrive: set the folder to "Always keep on this device" to avoid partial-sync corruption.
- `stylua --check` reports 130 files unformatted (advisory; not applied to avoid churn).
- selene: 0 errors, ~120 style warnings (multiple_statements / unused variables).
- **Gun meshes** are AI-generated: proportions vary per model and the art's own sight line is only approximately aligned with the procedural Optic attachment used for ADS. Melee weapons and grenades are still procedural (PLACEHOLDER). First-person arms are still block parts.
- `ServerStorage.ArtLibrary_StudioBackup` exists only in the open Studio session (duplicate of the repo copy); safe to delete.
- **Leviathan** is not yet "multi-part": tentacles are timed hazards, not separately shootable entities. Its arena is the BoatHouse dock; there is no swimmable water volume.
- **Frostbite** has no terrain (all parts); ridges are wedge walls. Frozen-lake "IceHole" is cosmetic.
- Boss tuning (HP/damage of the 4 new bosses) is first-pass and untested with a full squad.
- Stalker flashlight reveal uses the character's facing (server has no camera direction), so a player strafing sideways may not reveal it.
- **Controls testing gap:** Studio's input injector delivered gamepad codes instead of keyboard keys and dropped some buttons, so keyboard bindings were verified by unit specs and the server paths by firing the same remotes, not by real key presses. Flashlight via D-pad ← was verified end to end. Please try the keys in a playtest.
- On a controller, when a menu item is selected, the first **B** press clears the selection (Roblox UI navigation); the second closes the screen.
- Touch layout for the new buttons (crouch, flashlight, ability, inventory/map/pause) is untested on a real phone.
- **E2:** item durability is not implemented: weapons have no wear system, and adding one would touch every weapon's balance, so it is deferred and logged in DECISIONS. Materials have no use beyond Workshop recipes yet (more recipes come with E3 crafting).
- **E2:** trading was tested only for its rejection paths (self, missing item) in a one-player playtest; a two-player hand-over has not been tried. Please test with two clients (Studio "Test → Clients and Servers → 2 players").
- ~~**E2:** shop rows that cost scrap said "Not enough credits."~~ Fixed in E3 (per-currency messages).
- **E2:** when crafting would overfill a stack (e.g. 5/6 bandages + recipe gives 2), the extra is lost. This is the existing addItem cap behaviour.
- **E2:** bleed ticks use the normal damage path, so they also trigger the hit feedback (screen flash/indicator) every 0.5 s while bleeding.
- **E3:** the purchase-confirmation dialog was not clicked through in Studio (purchases were tested by calling the server directly); please buy something priced 400+ once to see it.
- **E3:** cosmetics were checked only on the local character (helmet model present); how they sit on different avatar body types (R15 proportions, bulky avatars) and whether hats clip under the helmet hasn't been seen with real avatars or a second player.
- **E3:** all screens were tested in a short, wide Studio viewport (~1466x554). The layout adapts (compact header, preview shrinks), but on that size the detail pane shows only the preview, price and button; check on a normal 16:9 screen and on a phone.
- **E3:** shop sounds (purchase, cash) are silent: no audio ids exist in the project.
- **E4:** Gate Assault turrets were rebalanced after the first playtest (the original values wiped every wave before it reached the gate). The new values (Config/FortDefense tiers) are untested against a real wave with players defending; tune after a squad playtest.
- **E4:** the obstacle course and range drill were driven by server-side checkpoint moves and the admin `course` command; nobody has run the course with real movement yet (vault/climb heights may need tuning). Its ProximityPrompt could not be triggered from Studio's scripted client, so the interact -> start path is verified only by code reading.
- **E4:** range drill scoring by real shooting was not tested (a drill was started and ran out with score 0); the elite faster-target mode was not watched.
- **E4:** base decor is local to each player (you see your own tiers on the facilities); squadmates with other tiers see different dressing. Turrets and the siege are shared (best tier present).
- **E4:** turret shots have no sound (no audio ids in the project); muzzle flash and tracer only.
- **E4:** the supply-beacon request only puts a RADIO_BEACON item in the backpack (the existing beacon then calls the drop); it does not drop a crate directly.
- **E5:** nobody has driven the new Sedan/Pickup on the roads with real keyboard input (Studio's input injector can't drive); the suspension height (`ride`) was set from the controller's formula and the parked pose was checked visually, but handling, top speed on asphalt and bed riders' seat positions need a hands-on drive.
- **E5:** the Parking terminal call was tested through the server remote with the fort bays temporarily untagged (the player was standing inside the motor pool); calling a car while actually standing at a far lot was not walked to.
- **E5:** paint is solid colour only (no camo patterns/decals: those would need texture assets). Older armoured vehicles paint their main hull panels only; armour skirts, bumpers and dark trim keep their colour.
- **E5:** the shop shows a car emoji instead of a 3D preview for vehicles (vehicle models are built on the server only); unchanged from before.
- **E5:** no engine/tyre/brake sounds (no audio ids in the project).
- **E5:** while the mouse stays over a paint swatch, its tooltip draws above the purchase confirmation dialog.
- **Test fleet is currently ON for live servers.** `Config/Vehicles.testFleet` has `enabled = true` and `studioOnly = false`, so a published server would hand every player free tanks, helicopters and jets. This was not changed in E13 (it may be deliberate for a private test server); `python tools/release_check.py` reports it as a BLOCKER. Set `enabled = false` (or `studioOnly = true`) before a public release. Test vehicles count as your one active vehicle and are recycled like any other.
- **E6 shelters/landmarks.** Safe-house securing and Ironworks power reset when the server restarts (not saved). The metro tunnel is lit by daytime ambient light through its open ends, so it is darker at night than by day. The harbor water ends in straight cuts north and south. Zombies only bash a door they are pressed against while chasing or investigating; they don't look for doors to break into on their own. Survivor-camp NPCs are static models (no animation). Old Margaret restoration at the scrapyard is not implemented (the parts are still collected as before). Safe houses are not marked on the map yet.
- **E7 hazards.** Warmth is session-only (resets on respawn to full). Zombies ignore the cold and toxic water. Radar sweep results are text toasts only (no map markers). Radar dish spin is client-side decoration. E7 landmark screenshots were not captured: the Studio viewport stopped rendering 3D during the session (HUD still rendered); the landmarks were verified by part counts and gameplay tests instead.
- **E8 missions.** Zombies do not deliberately target escorted NPCs (they are hurt by infected next to them and lure idle ones). Escorts move in straight lines with catch-up teleports (no pathfinding), and ride hidden inside vehicles. The dialogue trees are short (3 topics per NPC). Fort NPCs keep the existing procedural model (no animations). Escort-start and dialogue "Open the briefing" were tested through admin commands and remotes, not by pressing the real prompts.
- **E9 co-op.** The squad panel and teammate markers could not be tested with a second real player (Studio MCP runs a single-player test); they were checked to load without errors and are covered by the status logic tests. In one Studio test the engine's auto-respawn did not fire after a death; DeathService now respawns the player itself if they are still dead 2 s after the respawn delay (cause not identified). Weakened is reset by a respawn and is not saved. A meal's max-health bonus (ShopService) and Weakened both set MaxHealth; whichever applies last wins.
- **E10 PLACEHOLDER audio.** Every sound slot in Config/Audio is still empty (277 slots incl. the new footsteps/world ones), so footsteps, doors, crows, rats and wind are silent; the visual parts (prints, splashes, wind debris, birds, rats, lights) work. Press F7 in Studio for the per-category PLACEHOLDER count. Wildlife is cosmetic (can't be shot), rats move at 10 Hz and can clip small props, footprints are flat parts (no decal texture). Footprints/screenshots: verified by counts (8 prints over a 45-stud walk in Frostbite snow; interiors 20 lit/49 flicker/21 red/56 dead before power, 106 lit after), not by screenshot: the Studio 3D view did not render during the session.
- **E11 Black Ledger / endgame.** Turret and drone sounds (fire, windup, destruction) are PLACEHOLDER (none wired yet; the units are silent). Drones fly in a fixed circle and pass through walls on tight sublevel corners. Turret aim rotates parts directly (no hinge). Collectibles still below design: documents 38/60, audio logs 30/40. Not tested in Studio: the squad-panel title (needs 2 players; solo shows no teammate rows) and the Ending attribute after a rejoin; tested: units lock on and fire at the gate and Sub2, kill + explosive multiplier + reward (admin `ledger`), 12/12 beacons -> beacon set, Cure ending -> Lifebringer helmet + title toast. ProximityPrompts could not be triggered by the Studio test tools (key presses don't fire them), so collection was tested through the admin `collect` command, which runs the same server function.
- **E12 front end / perf.** Re-measured in E13 (see CHANGELOG): the 30-zombie zone B profile and the Range radius cut (Range is idle away from the range). Not tested: a real phone (UI scale floor 0.72, touch buttons excluded), gamepad navigation of the main menu, and the Operator 3D preview image (the preview model is built, 43 parts and no scripts, but Studio screen captures rendered no 3D in that session). Escape opens Roblox's own menu (Roblox reserves it); P is the in-game pause. Widgets sized by screen fraction (e.g. the vehicle HUD when compact) are not auto-scaled.
- **E13 hardening.** DataStore paths (session lock, size guard, lost-lock flag) are verified with a fake store in unit specs only: Studio has no DataStore until the place is published, so a real save/load round trip, a server hop with a held lock and a real 4 MB profile have not been tried. The "progress not saving" badge was seen in Studio (reason `nostore`) in English and Arabic; the `lost-lock` / `too-large` paths were not triggered live. The remote poison test finds a valid baseline for 45 of 50 argument checks (the other 5 need specific config ids and are only tested with all-invalid arguments). The live junk-argument pass covered the 24 no-argument remotes (SkillRespec skipped on purpose), not every remote. There is no admin invulnerability command; the zone B perf capture used a temporary server-side health override.
- **E14.** (E14b: the first-person hold was rebuilt and checked on screen in Studio for the SMG, assault rifle, pistol, pump shotgun, sniper, knife and aiming down sights.) The support (left) glove is mostly hidden under the handguard from the eye; the arms are rigid parts with no fingers animation, and the stubby SMG stock shows as a block at the right edge. Real keyboard and controller driving could not be pressed by Studio's input injector; driving was verified through the same code path with a Studio-only test hook (`TestDrive` attribute). Vehicle sounds remain PLACEHOLDER (no audio ids). Arms are procedural parts, not an animated rig (no finger/reload animation yet). Map labels can overlap where places are close (Armory / Testing Yard). The minimap shows the Greywood street grid only as places, not streets (only Config.Roads highways are drawn). Gamepad zoom on the full map uses the on-screen + / − buttons.
- **E14b.** Free aircraft: the Sparrow spawns on the Raven Airfield runway (a long trip from the Fort: the teleport is exempted from the anti-teleport check); if all runway slots are busy the kiosk answers "pad busy". Keyboard/controller flying was verified through the Studio test hook (same code path), not by pressing keys. First-person guns are untextured dark metal by choice (see DECISIONS).
- **E15.** Checked in Studio:
  - Test panel: vehicles, weapons, world and missions tabs.
  - Vehicle and weapon buttons.
  - Mission guide (line, beam, edge arrow).
  - World 8 build.
  - Quarry Colossus: spawn, phase 2 rockfall, kill.
  - Kodiak and Frostline in hand.

  Not checked in Studio:
  - Typing real chat commands: the MCP test cannot type into chat. Parsing is covered by unit tests, and the legacy-chat open-panel path was checked by setting the attribute the server sets.
  - The shop's new class sub-chips (no way to open the shop prompt from the test tools).
  - A full run of the three quarry missions: their objectives and POIs are checked by specs.
  - `/skip` through the finale to the ending.

  Known gaps:
  - The quarry pit is a raised terrace ring at ground level (the world is flat), not a dug hole.
  - Scattered props can land inside the pit.
  - The rockfall boulder sound is PLACEHOLDER (no sound ids yet, as for all E10 audio).
  - Opening the Test panel focuses the first tab button (gamepad focus frame) even when using a mouse.
- **AZERTY not tested on a real AZERTY keyboard:** the detection (GetStringForKeyCode(Q) == "A") and the map-key move are written from the Roblox docs; this test machine is QWERTY. Keyboard injection does not reach the game in the Studio test tools, so no key was pressed for real.
- **Intro film timing in Studio:** Studio stops rendering when its window is in the background, which pauses the film (players' game windows are focused, so they are not affected).
- **Specimens are static** (no idle animation) and the intro has no sound until the audio ids are pasted.
- **Weapon fire-rate timer is per player, not per weapon**: right after switching to a slow weapon (KODIAK, BEACON) the first shot can be refused until the previous weapon's interval passes.
- **No level-1 weapon in the Armory**: a new player must reach level 2 before buying any weapon (starter HORNET/P9 are free).
- **Vehicle aiming was tested through the remotes, not with a real mouse:** the Studio test tools cannot turn the
  locked camera, so the tank/heli kills were made by sending the crosshair point directly. The crosshair-to-world
  ray (aimPoint) is simple, but a real-mouse check is still owed.
- **Tank cannon dead zone:** the cannon cannot dip below 8°, so zombies right against the tank can only be hit with the
  hull machine gun (right click) or by reversing.
- **Turret pose differs slightly between client and server** (a few studs at the mantlet). Pilot and hull guns aim at
  the crosshair point on the server, so they hit; the cannon still uses the client's yaw/pitch, so a shell can land a
  little off the crosshair (its splash usually covers it).
- **Dressing:** ~9,700 extra parts. Studio physics stayed at 60 FPS, but not profiled on a phone. Lower
  `Environment.dressing.counts` (or set `enabled = false`) if mobile frame rate suffers. City streets in Greywood
  got no car wrecks (road paint and kerbs leave too little clear space); wrecks are in the other regions.
- **3 voice sheets waiting for Roblox moderation (2026-12-18; still refused 2026-12-24, covered by E48 speech):** en_2, en_3 and fr_2 return "Asset is not approved
  for the requester". Until Roblox approves them, the English recordings, escort lines, radio messages and trader lines
  and the French recordings/escort lines play as subtitles only. If Roblox rejects one, re-upload that file and run
  `python tools/audio/apply_ids.py` with its new id. The other 64 audio assets load and play.
- **Voices are text-to-speech**, not actors: clear but robotic, and male characters are pitched-down female voices
  (the only installed English voices are Zira and Hazel). Check that the Windows voice licence covers your use before
  a commercial release; recording real actors later only needs new sheets and `gen_voices.py`-style offsets.
- **No Arabic voice:** Arabic players hear English voices with Arabic subtitles.
- **E16 voice sheets not uploaded (PLACEHOLDER: subtitles only):** `assets/audio/voice/en_4.wav` and `fr_4.wav` hold
  the 26 new lines (world arrivals, boss reveals). Config/Voices has `id = ""` for them, so those lines show subtitles
  with no voice until they are uploaded and their ids applied (docs/MANUAL_STEPS.md).
- **E16 aiming at barrels with a real mouse was not tested:** the Studio test tools cannot turn the camera (recoil
  climbs and stays up), so the barrel chain reaction was tested by sending the fire remote in the barrel's direction
  (same server path as a real shot). Streaks / multi-kills were tested with `/killnear`, which counts kills the same way.
- **E16 fuel barrels hurt players** (up to 38 damage at the centre, by design: friendly fire). They cannot be set off
  inside safe zones. Airstrike bombs never hurt players.
- **E16 golden runner** runs straight away from the nearest player and can get stuck against walls or buildings
  (it still escapes after 45 s). Only one at a time per server.
- **E16 flung bodies** use server physics (unanchored, colliding) for 8 s and are not reused by the zombie pool; many
  explosions at once cost some server time (not profiled with 30 zombies).
- **E16 mountains** are stylised two-wedge ridges (low-poly look), not terrain. Planes can fly over the wall and the
  mountains (there is no invisible ceiling); on foot and in ground vehicles the wall stops you.
- **E16 countryside parts:** ~4,600 extra parts (world total ~14,000 + dressing). Server and Studio stayed smooth;
  not profiled on a phone. Trees and mountains are plain parts (no LOD).
- **E16 scenes protect the player** (no damage) for the scene length + 4 s, once per world / boss per profile; a
  player could use an arrival scene to escape a fight only once per world, and only when no infected is within 45 studs.
- **E17 audio checked in Studio by measurement, not by ear:** the mixer graph, music, wind, a 3D explosion (meter
  peak 0.94, quieter at 600 studs), shell shock, ducking under a radio line and a scene, the low-health muffle and
  voice-sheet slices were checked with an AudioAnalyzer and property reads. Nobody listened to the overall mix.
  Bus gains and curves may need tuning by ear (all in Config/Audio.mixer).
- **E17 indoor reverb** follows the server's Indoors attribute (shelters and buildings with interiors). Ruins
  without a roof count as outdoors.
- **E17 engine sounds** (Roblox's default character sounds, such as the jump sound) still use the legacy system and
  are not routed through the mixer. Only SoundService.Volume (the master slider) affects them.
- **E18 residents are not synced between players:** each client runs its own copy, so in co-op two players can see a
  resident in different places. The routine, time of day and siege state are the same for everyone.
- **E18 residents have no collision:** you can walk through them (walkers stop when you stand in front of them).
- **E18 "inside" is a vanish at the barracks door**, not a walk through an interior. The walk grid is scanned once at
  start, so a Fort building added during play isn't avoided until rejoin.
- **E18 checked in Studio by data, not every view watched:** the build (19 residents, no errors), walking speed, the
  patrol route along the wall, night (7 inside, 4 at the campfire), siege (11 inside, guards at the gate) and back,
  and a guard's turn / salute / speech bubble were checked by script. Screenshots: the mechanic at the car, the medic
  and patients at the cots, the campfire at night. A real `/siege` (FortDefenseService) was also checked: civilians
  inside and guards at the gate within 20 s. Not tested: how the speech bubbles look on gamepad / mobile.

## E20 — creature expansion
- **Worlds 12–20 have no open map yet.** They are played only in the Proving Ground arena (one themed arena
  per world, waves → mini-bosses → boss). Worlds 1–11 have their open region on the map (8–10 since E21).
- **Not seen in Studio yet:** the creature bodies, their gaits and deaths, and all E20 effects. Studio's 3D viewport
  stopped drawing during this session (blank grey in edit and play), so these were tested by logic only.
  Restart Studio, then follow docs/PLAYTEST.md "E20 checks".
- Creature bodies come from AI generation. Proportions vary and there is no custom skinning: each limb is a rigid
  mesh on the R6-style rig, so elbows and knees don't bend.
- World tint on shared bodies was dropped. A SurfaceAppearance created by a script can't be published (Studio tried
  to upload texture packs and was rate limited), so bodies use plain `TextureID`. Each world's look comes from its
  glowing props and arena.
- Only one trial runs per server at a time. Other players can join it from the Worlds screen.
- Helicopter damage from ground infected ("can't reach above 14 studs") is covered by unit logic only; it was not
  flown in Studio.
- Boss balance (HP, damage, timings) is first-pass and was only tested solo with admin damage.

## E21 — regions for worlds 8–10
- **Not seen in Studio yet.** The viewport was still grey, so the three regions were checked by logic only: they build
  (908 / 700 / 716 parts, 14–18 ms each), each spawns only its own world's infected, and each boss arena spawns its
  boss. Look at them after restarting Studio (docs/PLAYTEST.md "E21 checks").
- The metro is "cut and cover": the tunnels run at street level under a concrete roof, not underground. Stairwells
  are decoration (the steps end at a dark floor).
- The new arrival scenes have subtitles but no recorded voice yet (the voice sheets only cover mission radio).
- The north is reached by one road (west link at x −400 then the far-north highway): an east link would cross the
  cemetery, so there is none. It is a long drive from the Fort; use `/goto J`, `K` or `L` to test.
- Mission objectives, rewards and boss balance in the new regions are first-pass.

## E22 — vehicle combat and controls
- **Play feel not checked by hand.** The fixes were measured with scripts in Studio (hits, kills, ammo, rearm cost,
  plane take-off and climb), not flown or driven with a real mouse and keyboard. See docs/PLAYTEST.md "E22 checks".
- **Keyboard:** the stuck-selection bug was fixed by reasoning and code reading. Studio's key simulator sends part of
  its keys as gamepad input, so real key presses could not be tested automatically. If a key still does nothing,
  note which key, where (on foot / in a vehicle / in a menu) and the keyboard layout (AZERTY or QWERTY).
- Vehicle health bars: infected show damage through hit markers, blood and kills; there is still no health bar over
  regular infected (bosses have one).
- A plane with nobody steering in mouse mode keeps flying where the camera points and can hit terrain.

## E23 — campaign core
- **Worlds screen not seen in Studio.** Studio's key simulator could not open the pause menu, so the rewritten Worlds
  screen was not looked at; its data and the Travel button's server side were tested with scripts.
- Saves only persist in a published place; Studio playtests use a temporary profile, so "progress survives a rejoin"
  was not tested.
- The brief asks for at least 5 main and 5 side missions, puzzles and 2 mini-bosses per world. Today world 1 has 5 + 10;
  worlds 2–11 have 1–6 required missions and few side missions; worlds 12–20 have none (Proving Ground trial only).
  Mini-bosses exist in every world's creature list (E20) but are not yet placed as mission targets.
- Sky beams: no purple "secret" beams yet (there are no secrets to discover yet). Yellow is the active main mission.
- Teleport to the Fort from the field is refused before 10 worlds are unlocked ("go to a travel point") — by design,
  but it may feel strict; walking, driving and flying still work.
- Cars and tanks are not limited to their home world: the final access rule ("any method between unlocked worlds")
  replaced that idea (see DECISIONS).

## E24 — story films and guide
- **Picture not checked.** Studio's 3D view was dark during this session, so the films were checked by what they put
  on set (cards, subtitles, 12 infected actors, 2–4 effects, grade, music, the boss stand-in), not by looking at
  them. Camera angles of the new threat / victory shots are relative to where the player stands and may clip into a
  wall in tight spots. Please watch a few (Pause → Story) and note any bad shot.
- The films are made in the engine (camera, actors, effects, subtitles). They are not pre-rendered video, and the new
  lines have no recorded voice yet (subtitles only).
- Film actors are simple procedural figures (the Fort resident rig), not the creatures' real bodies. Real bosses
  appear in their live entrance / death scenes; replays use a stand-in figure.
- The boss death scene needs the player within 300 studs of the boss when it dies.
- Replaying is only allowed in the Fort, and not while another film is marked as playing.

## E25 — bosses and secrets
- **Weak points count only for bullet weapons** (rifles, pistols, shotguns, snipers). Melee, flame / arc cones,
  grenades, rockets and vehicle guns damage the body as before but do not break weak points. The Origin's shield
  (35% damage until the three cores break) still applies to them.
- Weak points are glowing balls fixed to the boss's centre. On large, moving bodies (wings, tails, a head that turns)
  they may sit a little off the matching body part. The picture was not seen (dark viewport in Studio).
- The Origin is long with starter weapons: each core holds about 7–8% of its 26,000 HP. With the KODIAK rifle a
  core broke after 10–37 shots in testing.
- **Explained and fixed in E26:** the Origin that lost its body at 2% HP. The cause was an invalid turn-to-face when
  the boss landed exactly on the player; see the E26 notes.
- Secrets for worlds 18–20 still sit in the existing regions (those worlds have no region yet), so they can be found
  before those worlds open. They will move with E29.
- A secret's prompt shows only when the object is on screen and within 9 studs (Roblox prompt rule): look at it.
- Secret spots were checked by code (all 20 on a floor or low surface you can stand on or reach), not by walking to
  each one. Only the rubber duck was picked up in Studio.

## E26 — regions for worlds 12–14
- Seen in Studio: the island from its landing pad (grass, rim rocks, trees, the lift ring, infected) and the lab
  campus from a distance. Not walked through building by building; the village was only seen in its arrival film.
- Tested: lift **up** (refused while world 14 was locked, works after), falling off the edge (put back on the pad),
  teleport travel to world 14, the first island mission's outpost objective, entering M and N. **Not tested:** the
  lift **down**, flying a helicopter or plane up to the island, the boss arenas (Reaper barn, Genesis vault, Tyrant's
  perch) through their missions, the missions of M and N beyond arrival, infected falling off the island.
- The island's rim rocks have gaps and can be climbed; you can step off. That is on purpose: the fall catch puts you
  back on the landing pad. Infected that fall off are removed (they do not respawn below).
- The lab's containment tanks were changed from Glass to a see-through plain material (Roblox does not draw the
  coloured liquid behind Glass). The new look was not checked in a screenshot.
- The Proving Ground trials of worlds 12–14 are still there as optional extras; the campaign now uses the new
  missions for those worlds.
- Region boss fights, when started with `/boss` instead of their mission, happen where you stand, not in the arena.

## E27 — loot drops and weapon meshes
- The new weapon meshes and the pickups were **not seen in a picture**: Studio's 3D view stayed dark in every capture
  this session (the interface drew fine). The meshes were checked by data: each weapon builds with its mesh, 11–21
  parts, and the muzzle end points forward (compared with the AR mesh). Please look at them in first person.
- Generated meshes are one texture each; a few may sit slightly off the old procedural sights (same fitting as the
  E15 meshes: inside the old silhouette, top edge aligned).
- Crate ammo conversion and the pickup feed for crates were tested by unit tests only, not by opening a crate.
- In Studio's Edit place, `ServerStorage/_GeneratedHold` holds the generated originals used for this phase (not part
  of the project files). It is safe to delete; nothing reads it.
- Kills by the environment (barrels are fine: they count as the player's) and by turrets/allies leave no pickups.

## E28 — regions for worlds 15–17
- **Not seen in a picture:** Studio's 3D view stayed dark this session. The regions were checked by code (built,
  part counts 844–1,128, no overlaps, walls and roads by tests) and by playing: entering P, Q, R, travel to world 17,
  The Dynamo started from its arena, the three secrets on their floors. Please walk through them.
- **Not tested:** Warden Zero's and the Abyssal King's arenas through their missions (same code path as The Dynamo's,
  which worked), the missions of Q and R beyond arrival, the defend objectives of all three.
- Saltmere's water is a see-through sheet you walk through: it does not slow you or let you swim, and it fills the
  ground floor of the buildings too. The "tide" hazard of world 17 is the boss's, not the water's.
- The prison's outer wall has one gate (south, facing the road). Zombies inside spawn inside; the wall can't be
  climbed, so the gate is the only way in or out on foot.
- The power plant's arcs are fixed bolts with sparks; they don't hurt you (decoration, like world 15's trial arcs).
- When you enter a region right after `/worlds`, its achievement can wait until your next visit (seen once for P).
- E29: worlds 19–20 are switched off but their data stays (Ecosystems / trials / secrets keep their `world` 19–20
  field; their eggs now sit in world 18). The Eclipse fight was not run through in Studio (same arena code as The
  Origin's, which spawned). The crater arena was checked by position, not by sight.
- E29: the prompts don't work while the main menu is open (deploy first); a test with the menu open looked like a
  broken boss gate.

## E30 — weapons, boss looks, egg films
- A suppressor or brake can sit slightly in front of the barrel tip on some generated gun meshes (the attachment is
  placed on the procedural barrel, which can be a little shorter than the art).
- A gun you pick up that you don't own is yours for that session only; it isn't saved. A dropped gun you own is
  still in your inventory and can be equipped again from Inventory → Weapons.
- In the small Studio window the shop shows the first 2–3 bars; scroll the detail for the rest.
- After you pick a card in the shop, the grid can jump to another scroll position (seen once, earlier behaviour).
- The scope hides the HUD while you look through it; if a film starts while you are scoped in, the HUD comes back
  when you stop aiming.
- Studio test limit: the test tool's keys count as a gamepad, so X / Tab were tested through the same remotes the
  keys fire, not by pressing them. The mouse was used for the Gunsmith, the shop and aiming.
- (Fixed in E32: phones have a Drop button; on a gamepad use the Drop button in the Inventory.) The scope keeps the
  phone buttons on screen.
- The 20 boss entrance films were checked by data (each has its film, style and colour); seen in Studio: The Dynamo.

## E31–E35
- **Performance**: 30 Walkers at the Hospital (34 zombies) gave a server frame of 27–35 ms in Studio (budget 22 ms).
  Studio runs server and client on one PC, so a live server may do better, but this is not proven. Not fixed yet.
- **Multiplayer not tested with real players**: friend invites, reserved-server launch, cross-server matchmaking and
  rejoin, 2–6 player difficulty and leader handoff with real clients are BLOCKED in Studio (TeleportService and
  SocialService do not work there; the local multi-client test was not run). The logic has unit tests.
- Max players per server (6+) must be set in Game Settings → Places; Rojo cannot set it.
- Boss scaling was checked solo only (TeamScale = 1).
- The phone layout (new buttons) was not checked in the Device Simulator.
- An unexpected Duo party appeared in one test session 20 s after boot; probably input from the person at the PC,
  not reproduced.
- Branding: name ideas and the thumbnail plan are text only; no icon or thumbnail images were made or uploaded.
- Fixed (E35): "Asset type does not match" warnings for every creature mesh id: the art preload passed mesh ids as
  image strings. It now preloads only the textures.
- E36: the Left Alt key (free the mouse for the menu bar) could not be pressed by the Studio test tool; the bar
  buttons were clicked with the mouse. Check Alt by hand in Play mode.

## E39–E40
- Not tested with 2 real players: reviving (hold 5 s), and rejoining a teammate (teleport next to them, boss fight
  first). Solo Studio checks only: downed screen, wait, give up + confirm, respawn, rejoin button, "nobody to rejoin"
  answer, death when nobody is left. The logic has unit tests.
- Saving cannot be checked in Studio while the place is not published ("Progress is NOT being saved" banner). The
  save code has unit tests with a fake DataStore (save then load on another server keeps level, XP, credits,
  missions, worlds, guns). Real check: publish privately, turn on API access, play, leave, rejoin.
- Zombies ignore a downed player (seen in Studio: 6 zombies next to one for 20 s, no hits). A downed player is safe
  but also does not draw zombies away from the reviver.
- Mission bot: rescue objectives are SIMULATED (needs a helicopter winch in real play); the facility puzzles are
  solved through the same server code a player uses, not by pressing keys.
- From world 12 on, a player who only plays main missions is near the required level; kills and side missions add
  more. Checked by unit test, not by a real playthrough.

## E41–E42
- The test tool cannot hold ProximityPrompts or press keys in the game. Loading a crate and saving at a checkpoint
  were tested through the same server functions (admin `supplyload`, `cpuse`), not by holding the prompt. Hold them
  by hand once in Play mode.
- "Start at your checkpoint after rejoining" needs a real save (DataStore). In Studio the profile is temporary; the
  save/load of the checkpoint has a unit test, and the respawn-at-flag path was seen in Studio.
- Crate loading with 2 players (squad mate's vehicle) not tested.
- Players stay protected inside the Fort during a Fort defend mission (safe zone): easy, but they cannot die there.
- The first-person view of the held crate was not checked on a phone screen.

## E43
- Going down / up and the secret grates were tested with the admin hook `uwuse` (same server function as the
  prompt), not by holding the prompt. Hold them by hand once.
- No vehicles underground (by design for now): a vehicle stays at the entrance.
- The minimap/full map shows the surface only; underground caverns are not drawn (entrances are, ▼).
- Caverns are big boxes with dressing (rock walls, not sculpted terrain); the look was checked in Studio screenshots
  of an Edit-mode preview, not in a real play session on a phone.
- Only worlds 1 and 2 have an underground (pilot); worlds 3–18 unchanged.

## E44
- Lairs and the beam were tested with admin hooks (`mbgo`, `mb ... kill`, `mission`, `skip`), not by fighting the
  mini-bosses by hand. A real fight against each world's mini-boss (balance, abilities) is not checked.
- Play-mode screenshots in this session showed no 3D (only the HUD), on the surface and underground alike, so the
  red beam and the lairs were checked through game state (beam colour, width, label), not by eye.
- Underground haze: found by reading the lighting code (the game's Atmosphere is added at runtime, not in the
  Edit-mode previews of E43). Now thinned below Y = -60; the in-game look underground still needs one look by eye.
- Underground lairs (jungle cavern, grotto) are not on the map on purpose (found by exploring).

## E45
- Phone layout checked in Studio's Device Simulator (Samsung Galaxy A06, 800 x 360, landscape) and on PC; not yet on
  the owner's real phone, not in portrait, not on tablets.
- The "New here?" hint toast shows for 8 s over the touch row on phones.
- Full-screen pages (Map, Inventory…) on phones: the Map was checked (fits, Roblox's top-left buttons cover a corner
  of the map); the other pages were not each checked on the phone.

## E46
- Public TEST panel: checked in Studio (2 tabs, vehicle + weapon work), but the server cooldown was not exercised.
- PC: with the first-person mouse locked, clicking the TEST button fires the gun; use F8 (or free the mouse first).
- Balance: free weapons and vehicles for everyone skip the shop / unlock progression (owner's choice, see DECISIONS).
  A free tank or jet can be spawned anywhere, also in boss fights and defend missions.
- The phone camera fix (thumbstick no longer turns the camera) is not yet re-checked in the Device Simulator or on a
  real phone.
- The button still reads "TEST (F8)" on phones, where there is no F8 key.

## E47
- Not tried: phone / gamepad, two players (how others see seated riders), flying the helicopters and planes with the
  new bodies, the tank cannon reload, sitting in every seat. Checked by hand: SEDAN, COBRA, KESTREL, TITAN, BASTION.
- Meshes are AI-generated: small lettering and details are approximate, and a few look slightly toy-like (SEDAN).
- Planes: the mesh also has wheels moulded in, so with the gear up the moulded ones may still show. Not yet checked in
  flight.
- The Output window shows "No asset content representation found" for some new meshes; they were drawn correctly.
- After publishing under a different account or group, the meshes may need permission (Creator Hub > asset > access).
- The Studio playtest logged server frames of about 29 ms (budget 22) on the owner's laptop; not compared with E46.
- Older warning, not from E47: the client does not listen to the remote `DirectorState` ("queue exhausted").

## E48
- Played end to end by script (real prompts, kills by a test command): the horror missions of worlds 1, 12 and 13. The
  other 15 share the same code and were only visited and photographed. Nobody has fought a boss by hand yet.
- Not tested: two players inside, phone, gamepad, loudness and mood of the music (nobody has listened).
- About 62,000 world parts on the server (warning level 60,000); a client holds 9,000 to 23,000 through streaming.
- On a very small window the mission text sits on top of the minimap.

## E49
- Tested by script with real mouse clicks: the world 1 giant dies to tank shells (17 hits with the Cobra) and the
  mission moves on. World 5 was visited. The other 15 fields use the same code but were not fought.
- Not tested: driving the five new tanks by hand, two players in one tank, the giants against helicopters.

## E50 and E51
- Tested by script in live play: "No One Left Behind" of world 3 from the haven to the last step (kills by a test
  command), companions clearing a nest alone, the gangs of worlds 1, 5, 9, 13 and 16 against a player who stands still
  (down after 10, 6, 3, 3 and 5 seconds with starter gear and, except in world 1, the weakness after a respawn), and the
  horror chain of world 1 on the new ground.
- About 20 of the 90 places were looked at one by one. The others use the same pieces.
- Not tested: two players with companions, phone and gamepad, frame rate of the 3D grass on weak devices.
- The server holds about 71,000 to 77,000 world parts (warning level 60,000); clients stream a part of that.
- Building the world takes about 21 seconds in Studio.
- In world 12 the chapel stands partly in the wheat rows.

## E52 and E53
- Measured by script on the ground of world 3: Sedan, Pickup, Scout, Tiger H1, Tiger II and Kestrel. The other vehicles use the same
  code but were not driven. Planes were not flown after this change.
- Photographed in first person: Hornet, Riot-8, AR-X, T-9, Lancer, P-9, the knife and the lamp. The other weapons use the
  same arm and were not looked at one by one.
- Not tested: how driving and the gun motion feel by hand, phone and gamepad, passengers with a second player.

## E54
- Watched live: all 11 films in English (wings, cure, seal, burn and final only one page each), origin and landing in
  Arabic. No film was watched in French.
- Checked by script: a new player gets the opening film and then the intro, both can be skipped; first_horde plays its film
  once and not a second time.
- People with a 3D body have no walking animation. An escorted person glides.
- Not tested: a film with two players, phone and gamepad skip.

## E55
- Photographed: Abomination, Quarry Colossus, Hollow Reaper, Frozen Beast, Red Devil, Pale Queen and Fallen Seraph. The
  Abomination was measured in a live fight. The other bosses are covered by the spec (feet on the ground, no broken pose).
- Bodies have six parts, so knees, elbows and jaws do not bend.
- Not tested: how the shaking steps feel by hand; Settings > camera shake turns them down.

## E56
- Measured in Studio on the development PC (82% busy with other programs, server and client in one process): 17 to 24
  frames per second, about the same with 18 and with 48 infected. The game's own scripts cost 70 ms per second on the
  server and 86 ms on the client. The frame rate of a published game on phones was not measured.
- Gamepad: the lamp button steps through lamp, goggles and off. A flare is thrown with the throw button once no other
  throwable is left. Not tried with a real gamepad.
## E57
- In a published game the joints need "Allow Mesh / Image APIs" (docs/MANUAL_STEPS.md); without it bodies are stiff.
- The first body of a kind is stiff for a few seconds until its four limbs are read. 256 limbs were prepared in one
  Studio session without a failure; not measured on a phone.
- 45 attacking infected close by cost about 4 ms per frame in Studio on the development PC.
- Fingers do not move; hands are part of the arm mesh.

## E58
- Limbs are judged by where the shot passes the standing body, not by the moving mesh. A raised arm counts at its side.
- Tried live in Studio with one player: leg shots to limp and crawl, an arm shot, searching a corpse and a pretender.
  Not tried: two players shooting the same infected, and a phone.

## E59
- Tried live with one player: a real death, the return, the reward, a red night with infected getting up. Not tried:
  two players with an enemy each, and an enemy loaded from a saved profile (Studio does not save here).
- An enemy that carries a robe or odd shape grows by up to 32%: very narrow doors may stop it for a moment.

## E60
- The physics of 50 walking bodies costs 7 to 12 ms per server step in Studio. That part is unchanged.

## E61
- Tested with one player. Which building a plot shows with several players, and what happens when one leaves, needs two.
- Goods that grew while you were away were tested in the rules, not with a real saved profile.
- Dogs growl with an existing sound at a higher pitch; there is no bark in the sound list yet.
- Balance of the assaults against a level 3 base needs playing.

## E62
- The arrows show on foot only; in a vehicle the gold beam and the map lead you.
- Seen in Studio in English on a small window. French, Arabic and a real phone screen need a look.

## E63
- Played alone in Studio, with test tools (god mode, ammo, clearing infected) for the long ones. Difficulty with a normal
  player, two or more players, a phone and a gamepad still need playing.
- Saved wins and the bonus for all 18 were tested in the rules, not with a real saved profile.
- The kraken takes about 200 hits with the starter gun: bring ammo.
- Not photographed while running: hammer, mammoth, railway gun, plant, coil. The worm's longer ribs were not seen yet either.

## E64 / E65
- Not tested: several real players, a real phone, a real gamepad. The free shop was tried as a tester, not as a public player.
- Not looked at: the new place of the world 6 landmark (moved out from under the reservoir), 13 of the 17 new films.
- The German tanks are stylised: their hulls are shorter than the real ones.

## E66 / E67 / E68
- The bigger map takes about 26 s to build when a server starts (the terrain alone 11 s).
- Beacon, treasure, fishing and the balloon were played in worlds 1 and 2 only; the other worlds use the same code and were checked with tests and photos.
- With several players in one balloon or at one beacon: not tried yet.
- The numbers of Balance.ease are a first choice; say if it is too easy now.

## E69 / E70
- Parachute, zip line and race were played in worlds 1 and 5; the way of the line, the target and all 180 gates were checked by script in all 18. Four gates have a small tree or rock in them, with room beside it.
- ~~World 11: the road to the sky lift runs through the landing target.~~ Goes around it since E72.
- The race was run on foot by walking; the car was set down at each gate by a script, not driven around. The rewards for a full page and the full book are covered by tests of the rules, not played.
- Frame rate on the development laptop (game server and player on one machine): 33 to 44 in the new lands.

## E71 / E72 (animals and survivors)
- Tested by one player in Studio: taming, scaring, riding, charging into walkers, one whole survivor story (world 1, letter to world 8), all camps, texts in three languages. The other seventeen stories use the same code but were not played through.
- Not tested: several players around one animal or survivor, a real phone, a real gamepad, saving on the live game, being thrown off by a hard hit, the new TEST buttons by mouse (their commands were).

## H0-H9 (story chapters)
- What was not tested is listed in TEST_REPORT.md.
- Without "Allow Mesh / Image APIs" in the published game the levels are plain boxes.
- For about 20 seconds after a server starts the menu shows the Fort by day, until the station is built.
- Two story sounds (117535135632035, 127105577064352) are "not approved for the requester" in Studio and stay silent; 203785492 has the wrong type.
- Tomas, Ines and Jonas stand still: no idle movement.
- Other players do not see how far up or down your gun points.
- In a narrow window the weapon bar covers part of the ammunition number.
- Studio prints "Setting GuiService.SelectedObject to invalid GuiObject" when some screens open; no effect was seen.
