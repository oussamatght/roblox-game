# PLAYTEST GUIDE: test the whole game, start to end

How to test TASK FORCE ECHO in Roblox Studio: what to click, and the commands that skip the slow parts.
Test tools only work in Studio, or for user ids listed in `Config/Balance.adminIds`. The server checks every command.
E46: every other player (live servers too) gets the TEST button with only the **Vehicles** and **Weapons** tabs
(any vehicle, any weapon in hand, Full ammo; short cooldowns). Turn that off with `Config/PublicTest.enabled = false`.

## 0. Start
1. Run `rojo serve default.project.json` in the project folder, then press **Connect** in the Rojo plugin in Studio.
2. Press **Play** (F5). Wait for the main menu, then click **Deploy**.
3. In the Output window, look for `[Boot] unit tests: 293 passed, 0 failed`. Any failure is a bug: send the line.

## 1. The test tools
| How | What |
|---|---|
| **TEST (F8)** button under the minimap, or the **F8** key | Opens the Test panel |
| Chat: type `/test` and press Enter | Opens the Test panel |
| Chat: `/help` | Opens the panel; the Help tab lists every chat command |

Test panel tabs:
- **Vehicles**: one button per vehicle (car, pickup, bike, jeep, truck, APC, 2 tanks, 4 helicopters, 2 planes). It appears next to you and puts you in. Get out with **F** (controller **Y**).
- **Weapons**: **Own all weapons** unlocks every gun in the shop. Each weapon button puts that gun in your hands now. Grouped by class: pistols, assault rifles, SMGs, shotguns, snipers, LMGs, specials, melee.
- **Player**: +10,000 money, +200 scrap, +5,000 XP, heal, god mode on/off, +5 medkits.
- **World**: teleport to any world (Fort hub, then Worlds 1 to 8), set day or night, clear weather, spawn 5 zombies, remove all zombies, hurt the nearest enemy (3000 damage; bosses first).
- **Missions**: every mission by chapter (main story in amber). Click one to start it. **Skip objective** completes the current step. **Open mission board** opens the normal board.

Chat commands (type in chat, press Enter):
```
/test  /help                 open the panel
/car /jeep /tank /heli /gunship /plane     free vehicle next to you
/vehicle COBRA               any vehicle id: SEDAN PICKUP SCOUT WOLFHOUND MULE BASTION COBRA TITAN
                             KESTREL ALBATROSS HORNET_H GUARDIAN SPARROW ATLAS
/weapon KODIAK               any weapon id in your hands (list: docs/WEAPON_REFERENCE.md)
/allweapons                  own every weapon
/money 50000  /xp 5000  /heal  /god
/goto I                      teleport: zone letter A..I, or a place name (CrusherHouse, BoatHouse, ...)
/mission quarry_foothold     start a mission     /skip   finish the current objective
/day  /night  /zombies 10  /clear
/boss QuarryColossus         spawn a boss in front of you
/hurt 3000                   damage the nearest boss (or zombie)
/golden                      a Golden Runner appears near you (it runs away; catch it in 45 s)
/drop bounty                 a power-up in front of you: ammo, bounty, airstrike, medic (empty = random)
/killnear 6 h                kill the 6 nearest infected now (h = as headshots, x = as an explosion): streak test
/siege                       start a Fort defense (residents take cover, guards hold the gate)
/cs arrive_B                 play a scene: arrive_B..arrive_I, boss_reveal (add a boss id: /cs boss_reveal IronJuggernaut)
```
Every command answers with a toast at the top right, for example `vehicle: COBRA ready`.

## 2. End-to-end checklist (about 30 minutes)
Tick each line. If something fails, note the step and the toast or Output text.

**A. Fort and menus**
1. Deploy. The HUD shows health, the minimap (top left), the money box (top right) and the TEST button.
2. Press **M**: the full map opens with all 9 worlds. Close it.
3. Press **J**: the mission board opens. Close it.

**B. Weapons (40 new and old guns)**
1. TEST → Weapons → **Own all weapons**. Toast: `allweapons: ...`.
2. Click a few: **Falcon Service Pistol**, **Kodiak Anti-Materiel Rifle** (bipod), **Frostline Arctic** (white finish), **Tempest Auto-12**, **Paladin Mk2**.
   - Each gun sits in the right hand at the lower right.
   - The barrel points at the crosshair.
   - Right mouse aims down the sights.
3. Shoot at the range or at zombies (`/zombies 5`). Ammo goes down; zombies die and pay money (+$ pop-ups).
4. Walk to the **Armory**, open the shop and click **Weapons**. The sub-chips **› Pistols**, **› Snipers**, **› Shotguns**, **› Assault rifles**… filter by class.

**C. Vehicles**
1. TEST → Vehicles → **Marlow Sedan**. Drive with WASD, Shift is the handbrake, **F** gets out.
2. `/tank`. Drive the Cobra, press **C** to change to the gunner seat, aim with the mouse, LMB fires.
3. `/heli`. Space climbs, Ctrl descends, W/S/A/D fly.
4. `/plane`. Space adds throttle, S pulls up at about 70 speed.
5. Or use the **Vehicle Testing Yard** in the Fort (Y on the minimap): free car, tank, helicopter and plane kiosks.

**D. Mission guide (where to go)**
1. TEST → Missions → **Ashfall Foothold** (Chapter 5).
2. Look for the three guide parts:
   - a **light beam** rising from the objective, visible from far away;
   - the **guide line** under the compass, e.g. `◆ World 8 · Ashfall Quarry · 1540 m · north-west`;
   - an **arrow on the screen edge** with the distance, while the target is off screen.
3. Follow it. Fastest is `/heli`, or a car on the north highway, then east past Ironworks and north up the quarry road. You can also teleport with TEST → World → **World 8 · Ashfall Quarry**.

**E. New world: Ashfall Quarry (World 8)**
1. Arriving shows **Dust to Dust** (achievement, +150 CR).
2. Look around:
   - the terraced quarry pit;
   - the Crusher House;
   - the conveyor and hoppers;
   - the Blast Store (red);
   - the Conveyor Hall;
   - the Worker Camp;
   - Outpost Ashfall at the entrance.
3. Missions in order: **Ashfall Foothold**, then **Breaking Ground** (take the charges at the Blast Store, then hold the Conveyor Hall), then **Crusher Pit** (boss). Use **Skip objective** to move fast.

**F. Boss: Quarry Colossus**
1. At the Crusher House, use the **Crusher House** prompt (E), or type `/boss QuarryColossus`.
2. The boss bar appears at the top. Phase 1: charge and slam (red circles: jump or move).
3. Below 60% health it calls **rockfall**: a red circle under you and a falling boulder. Keep moving.
4. Below 30% it also calls Brutes.
5. Explosives (Thunderclap) do extra damage. `/hurt 3000` speeds the fight up. When it dies, the **Rock Bottom** achievement appears.

**G. The rest of the worlds**
Teleport to each world with TEST → World, check that the place builds, and look for zombies and loot:
- World 1 Greywood City (Mutated Warlord in the mall)
- World 2 Raven Airfield (Screamer, hangar 1)
- World 3 Ironworks (Iron Juggernaut, steel mill)
- World 4 Blackpine Forest (Stalker, cave)
- World 5 Frostbite (Frozen Beast, ice cave)
- World 6 AEGIS Facility (Prototype, final boss, deep sublevel)
- World 7 Lakeside Dam (Leviathan, boathouse)
- World 8 Ashfall Quarry (Quarry Colossus)

**H. Ending**
The ending starts when the last story mission, **The Choir** (`aegis_prototype`, the Prototype fight in the AEGIS Facility), is completed.
1. Real way: play the amber Chapter 5 missions in order from TEST → Missions, and kill the Prototype in The Choir.
2. Quick way: type `/mission aegis_prototype`, then `/skip` twice (the chamber, then the boss step).
3. The squad votes **Cure / Seal / Burn**. The ending cutscene plays, and you get that ending's title and emblem.

## 3. Before publishing
- Studio has no DataStore until the place is published, so progress is not saved in Studio (the red "not saved" badge is expected).
- `python tools/release_check.py` must say 0 blockers. Today it lists 1 on purpose: the free test fleet (`Config/Vehicles.testFleet`) is on for everyone. Set `studioOnly = true` before a public release.

## E15b checks
1. **Full map:** press **M**. The whole world fits; click a coloured world → right panel shows threat, boss,
   buildings, distance and direction. Wheel to zoom in: building names, parking (P), caches, safe houses appear.
2. **Keyboard layout:** on an AZERTY keyboard the game switches by itself: walk with Z Q S D, press the key printed
   **M** for the map. Settings → Controls shows QWERTY / AZERTY and every key with your own labels.
3. **Money from kills:** leave the Fort first (zombies cannot be hurt inside safe zones). `/goto B`, `/ammo`,
   `/zombies 1`, shoot it: a "+$6 · Zombie kill" pop-up appears and the wallet goes up.
4. **Buying a weapon:** `/goto Armory`, `/money`, `/xp 300` (no weapon is level 1), open the Armory, buy COYOTE.
5. **Sounds:** silent until you upload `assets/audio` and paste the ids (docs/MANUAL_STEPS.md). After that: shots,
   reloads, footsteps, zombie growls, button clicks, engine/rotor loops, ambience.
6. **Intro film:** plays on first deploy; P → **Watch the intro** to replay. Check: story card, world tour with
   "World N · name" captions, the specimen hall (13 infected with names and counters), how-to-play cards showing your
   keys, Fort. Hold any key 1 s to skip; the HUD comes back afterwards.
7. **Map detail:** M, wheel over the Fort: building names once, people (☺), stations, test-yard pads; over Frostbite and
   Lakeside: lakes; Blackpine: forest. Wheel zoom stays under the cursor.
8. **Ground:** the Fort ground is green and no surface flickers between two colours.
9. **Tank alone:** `/goto B`, `/tank`. The camera sits behind and above the tank. Aim at a zombie with the mouse,
   left click fires the cannon (far targets), right click the hull machine gun (close ones). Kills pay "+$6".
10. **Helicopter:** `/heli` (Kestrel): left click fires the nose gun. `/vehicle HORNET_H`: left click gun, right
    click rockets. The panel shows the rounds left and the buttons.
11. **Realistic world:** walk through Greywood, Ironworks and Blackpine: grass clumps, rocks, mud patches, puddles,
    litter, car wrecks, oil stains and cracks on roads; clouds and sun rays in the sky.
12. **Voices** (after the upload): watch the intro (narration), talk to Voss / Anvil / Wrench / Okafor / Tanaka,
    open the Armory (trader greeting), start Lost Signal (radio, then SIGNAL's distorted voice). Settings → language
    French switches to the French voices.

## E16 checks (fun, realism, scenes, complete map)
1. **World arrival scene:** fresh profile (or `/cs arrive_B`): leave the Fort and walk into Greywood on foot. When no
   infected is close, a short film plays: the world name, then two narrated lines. Infected cannot hurt you during it.
   It plays once per world.
2. **Boss reveal:** `/goto D`, `/boss IronJuggernaut`. The camera shows the boss with its name and "BOSS ENCOUNTER";
   the boss stands still until the scene ends.
3. **Fuel barrels:** find a red barrel outside a safe zone (gas station: `/goto Route9Gas`), shoot it: explosion,
   screen shake, scorch mark; barrels close by go off one after another. Stand close and it hurts you too.
4. **Streaks and multi-kills:** `/zombies 10`, kill quickly (or `/killnear 6`): "DOUBLE TAP" … "MASSACRE" and
   "HOT STREAK +$20" banners with money.
5. **Power-ups:** `/drop ammo`, `/drop bounty` (timer chip, kill money x2), `/drop medic` (heal), `/drop airstrike`
   (red smoke, then 7 bombs on the infected around it). Walk over the floating orb to take it.
6. **Golden Runner:** `/golden`: a gold, sparkling runner outlined through walls runs away from you. Kill it within
   45 s for $350 + 200 XP + a power-up, or see "THE GOLDEN RUNNER GOT AWAY".
7. **Hats and bodies:** some infected wear a cone, bucket, party or chef hat; a headshot knocks it off. Explosions
   throw bodies; bodies stay 8 s.
8. **Realism:** shoot an infected (blood spray, blood on the ground), a wall (bullet hole), watch the right of the
   gun (spent cases fly out).
9. **Complete map:** `/goto MillerFarm`, `/goto PinecrestCamp`, `/goto CheckpointBravo`, `/goto HollowPines`: every
   site has loot and infected. Drive to the edge: the quarantine wall with towers, signs and the sealed South Gate,
   mountains behind it. M shows the whole country with the wall and the new places.

## E17 checks (audio)
1. **Sliders:** Settings → Audio: Master, Music, Effects, Voices. Each one changes only its own sounds (Effects:
   gunshots, footsteps, wind, UI; Voices: radio and NPC lines).
2. **Distance:** have a second player (or `/zombies 5` far away) shoot about 300 studs off. You should hear dull,
   distant shots; close ones are bright.
3. **Ducking:** start Lost Signal or talk to an NPC. The music dips while the voice speaks and comes back after.
4. **Shell shock:** shoot a red barrel 15–30 studs away (`/goto Route9Gas`). The world goes muffled and clears over
   ~3 s; music and voices stay clear.
5. **Low health:** `/hurt` won't hurt you, so let infected hit you below 30%: the world sounds duller.
6. **Rooms:** walk into a shelter or building with an interior. Shots and footsteps get a short room echo.
7. Studio: Window → Audio → Audio Activity Monitor shows the EchoMix buses and the EchoVoice emitters.

## E18 checks (living Fort)
1. **Day:** walk around the Fort. Guards at the gate, patrols on the walls, mechanics welding the car by the garage
   (sparks), the medic kneeling by two patients on cots east of the medical block, the cook at the pot by the mess
   hall, runners carrying crates between the garage and the armory, refugees wandering, sitting and talking.
2. **Reactions:** stand next to anyone. They look at you and sometimes say something; refugees wave; guards salute.
   Stand in a walker's way: they stop and say "Excuse me."
3. **Night:** `/night`. Most civilians walk to the barracks and disappear inside; four refugees sit around the
   campfire south of the plaza; patrols switch on torches.
4. **Siege:** `/siege` starts a Fort defense. Civilians run inside, every guard runs to
   the gate, and a guard near you shouts. Afterwards everyone comes back out.
5. In Studio, each resident model has a `Life` attribute (state:spot:act) for inspection.

## E20 checks (20 worlds, creatures, trials)
1. Restart Studio first if the 3D view is grey.
2. **Each world spawns its own infected:** `/goto C` (Ironworks), wait at night (`/night`). Only Iron* infected appear.
   Try `/goto D`, `E`, `H`, `G`, `F`, `I`: each has its own set.
3. **See a world's infected:** `/eco 5` puts one of each of world 5's eight creatures in a row in front of you.
   Check that the bodies look right (head on top, arms at the sides, facing you) and how they walk.
4. **Vehicle damage:** `/tank`, drive out of the Fort (`/goto C` while seated), `/eco 2`. The Iron Brute takes about
   12 of 1000 hull per hit (15 before the Cobra's armour); you take nothing. Try `/heli`, fly above 14 studs:
   ordinary infected stop hitting you, the fliers of world 14 (`/eco 14`) still do.
5. **Trial:** `/worlds` (unlock all), then Pause → Worlds → Enter trial on any world, or `/trial 8`. Waves 1–3,
   then the two mini-bosses, then the boss. `/trial skip` clears a wave. Watch for the warning circles, then the
   green "CORE EXPOSED" window after each attack rotation.
6. **Every boss:** Test panel (F8) → Infected tab → the red boss button of each world.
7. **Statuses:** let world 5 (cold), 7 (acid) or 15 (shock) infected hit you: the status label appears above the
   hotbar.
8. **Codex:** kill a world creature, then K → Infected: its entry is unlocked.

## E21 checks (regions for worlds 8–10)
1. Restart Studio first if the 3D view is grey. Open the map (M): a fourth row of regions north of the Dam, AEGIS
   and the Quarry, joined by the far-north highway.
2. **Iron Bastion (J):** `/goto J`. A walled base: south gate with tank traps, four corner towers, the Command Bunker
   in front of an earth mound, radar dish, helipad and a firing range. Only Bunker infected appear.
3. **Ashen Reach (K):** `/goto K`. Two cooling towers behind the Reactor Hall, a crater, green pools (walk in: you
   slow down and take damage), radiation signs, dead trees. Only Rad infected appear.
4. **Underline (L):** `/goto L`. Two covered metro tunnels with rails, dim lamps (every third one dead), a derailed
   car and a flooded stretch; a viaduct along the north edge; stairwells. Only Metro infected appear.
5. **Bosses:** `/goto IronBunker`, `/goto ReactorCore` or `/goto DepotTunnel` puts you at the boss door; hold E.
   General Ironclad, Meltdown or the Tunnel Maw appears 40 studs north of the building.
6. **First arrival:** on a new profile, drive into a region: the arrival scene plays once, and the "visit"
   achievement unlocks.
7. **Missions:** after `aegis_prototype`, the Bastion chain unlocks (bunker_foothold → codes → general), then the
   Ashen Reach and Underline chains. Check the guide arrow points into the new regions.

## E22 checks (vehicle combat, planes, keyboard)
1. **Tank gun:** `/tank`, drive out of the Fort (`/goto C` while seated). Put the crosshair on an infected and click:
   the shell lands on the crosshair, blood sprays, the hit marker shows and the infected dies. Right click = hull MG.
2. **Ammo runs out:** keep firing: the HUD counts `mag / reserve`; at 0 it shows EMPTY and says where to rearm.
3. **Rearm:** drive back to the Fort (`/goto Garage`), press **R** in the seat: credits are taken and every gun is
   full again (Garage → Service → "Buy ammunition" does the same). Outposts and helipads work too.
4. **Plane:** `/plane`. Hold **W** (throttle up): it rolls, lifts off near rotate speed and climbs. Move the mouse:
   the plane turns and banks towards where you look. **S** lowers the throttle. It never snaps back in the air.
   Settings → Flight assist → Beginner / Normal / Expert restores the classic keys (S pull up, A/D bank).
5. **Helicopter gun:** `/gunship`, fly up, left click on infected: blood, hit markers, the ammo counter goes down.
6. **Keyboard:** open and close a few screens (Garage, Map, Pause), then press M, Tab, R, 1/2/3: every key still
   works. On AZERTY the walk keys are Z Q S D and Map is the M key (Settings → Controls shows the labels).

## E23 checks (world access, travel, per-world gear)
1. **Locked world on foot:** new save, `/goto C` (world 2): within half a second you are back in the Fort with
   "World 2 is locked — finish world 1".
2. **Locked world in a vehicle:** `/tank`, drive (or `/goto C` while seated) into world 2: the tank is moved back with
   you still in the seat. Same with `/heli` and `/plane`.
3. **Teleport rules:** Pause → Worlds. World 1 → Travel works from the Fort. `/goto B`, then Travel → refused ("travel
   point"). Travel to world 2 → refused (locked).
4. **Finish world 1:** for each of lost_signal, first_horde, find_kessler, hospital_generator, mall_abomination run
   `/mission <id>` then `/skip` until it completes. After the last: "World 1 complete", "World 2 unlocked"; Worlds
   screen shows world 2 open; Travel to world 2 lands at its entrance and stays there; `/goto D` (world 3) is refused.
5. **Shop:** at the Armory, a world-3 weapon (e.g. Machete) says "Unlocked by a later world".
6. **Missions / boss doors:** a world-2 mission from the board before world 2 opens → refused ("world").
7. **All worlds:** `/worlds` unlocks everything: Travel works from anywhere, any region can be entered.
8. **Sky beams:** look up from the Fort: blue beams over side missions, red over boss lairs, green over captured
   outposts. Settings → Interface → Sky beams off hides them.
9. **Warnings:** entering a world above your level shows the recommended-level warning once.

## E24 checks (films, boss scenes, guide)
1. **Guide:** new save, deploy, no mission running: the line under the compass reads "NEXT: Operation Lost Signal
   (start it from Missions) · World 1 · …", with the yellow beam and the edge arrow; the map shows the target.
2. **Chapter film:** walk or `/goto B` into Greywood: "CHAPTER 1 — Greywood City", the Greywood shots, then infected
   walking at the camera through fire and smoke with an explosion. Hold any key 1 s to skip.
3. **Finish world 1** (`/mission <id>` + `/skip` for its 5 missions): after the last one the victory film plays
   ("WORLD 1 SECURED", then "WORLD 2 UNLOCKED — Ironworks"); the guide now says "NEXT: Iron Foothold".
4. **Boss scenes:** outside the Fort, `/boss Leviathan`: the entrance scene with a red flash. Kill it
   (`/killnear 25`, twice if its horde is closer): "TARGET NEUTRALIZED" scene.
5. **Story menu:** back in the Fort, Pause → Story: seen films have ▶, others 🔒. Replay a boss film: a stand-in
   figure the boss's size is in the shot. Outside the Fort the replay is refused.
6. **World 12+:** `/worlds`, then Worlds → world 12 → Trial: its chapter film plays when the trial starts.

## E25 checks (bosses, final boss, secrets)
1. **Weak point:** outside the Fort, `/god`, `/weapon KODIAK`, `/ammo`, `/boss FrozenBeast`. After its entrance
   scene a hint tells you where to shoot. Aim at the glowing blue ball on its chest: "Frozen Beast: weak point destroyed —
   armour cracked (0 left)". Try other bosses: each has its own points and effect.
2. **Final boss:** `/boss TheOrigin`: its own entrance film, then the hint. Shoot the body: little damage. Break the
   three cores (heart in front, spine behind, crown above the head): each break is announced, then normal damage.
   Each phase brings a taunt. Kill it (`/hurt 2000` several times): its own death film with the credits card.
3. **Secret:** `/goto B`, walk into the mall (Greywood): a small yellow rubber duck on a low shelf. Look at it, hold
   the interact key: "Secret found: … (1/20)", +250 credits. Walk away: a purple beam stands over it. The other 19 are
   listed in Config/Secrets.luau (one per world).

## E26 checks (regions for worlds 12–14)
1. **Lift locked:** new save, `/worlds 13`, walk to the sky lift station: it stands just inside the east wall, level
   with the middle row of regions (a pad with a light beam and a "Sky Lift" sign). Hold the interact key on the
   console: "World 14 is locked".
2. **Lift up:** `/worlds`, use the console again: you arrive on the island's landing pad, the world 14 film plays.
3. **Fall catch:** walk off any edge of the island: before you reach the ground you are put back on the landing pad
   ("You fell off the island. The lift beam caught you.").
4. **Lift down:** on the landing pad, use the console: you are back at the ground station. *(Not yet tested by me.)*
5. **Travel:** Fort → Worlds → world 14 → Travel: you land on the island.
6. **Village and lab:** `/goto M` and `/goto N`: the level warning, the arrival film, the region achievement.
7. **Missions:** `/mission sky_foothold`, reach Outpost O on the island: the objective completes. Then try
   `/mission sky_tyrant` and go to the Tyrant's perch on the storm spire for the Storm Tyrant fight.
8. **Boss body fix:** `/god`, `/boss StormTyrant` in an open area, stand still while it dives on you several times:
   it keeps its body and can be killed (`/hurt 2000`).

## E27 checks (loot drops, weapons)
1. **Kill drops:** deploy, `/god`, `/goto B`, `/spawn Walker 25`, `/killnear 25`. About a third of the bodies leave a
   pickup with a coloured ring: yellow = ammo can, green = cash, grey = scrap, red = supply box. Walk over one: it
   disappears and the feed above your ammo shows "+22 Light ammo" (or "+1 Bandage"); cash shows "+$12 · Picked up".
2. **Ammo full:** keep picking up ammo until the reserve is full (300 for the Hornet). The next ammo can stays on the
   ground and you see "You can't carry more of that."
3. **Crates:** search a crate holding a gun: ammo you find now matches your gun and appears in the feed.
4. **Weapons:** `/weapon BULLDOG`, `/weapon STINGER`, `/weapon SAWBACK`, `/weapon IRONCLAD`, `/weapon KODIAK`,
   `/weapon SPECTRE`: each has its own model (revolver, machine pistol, double barrel, bullpup, long heavy rifle,
   silenced sniper). Check that the muzzle points forward and the sights line up when aiming.

## E28 checks (regions for worlds 15–17)
1. **Enter:** deploy, `/god`, `/worlds`, then `/goto P`, `/goto Q`, `/goto R`: the level warning (54 / 57 / 60), the
   arrival film and the region achievement each time.
2. **Look around:** the plant's cooling towers (steam on top), chimneys, the transformer yard (blue arcs, sparks);
   the prison wall, gate, guard towers, the caged yard; Saltmere's flooded streets, sunken houses, lighthouse (its lamp
   turns at night), the broken bridge.
3. **Boss arena:** `/mission plant_foothold` + `/skip` until done, `/mission plant_grid` + `/skip`, then
   `/mission plant_dynamo`, `/goto TurbineHall`, hold the interact key at the turbine hall's north door: The Dynamo
   appears inside. Same for `prison_*` (SolitaryBlock) and `sunken_*` (DrownedCathedral).
4. **Travel:** Fort → Worlds → world 17 → Travel: you arrive at Saltmere's south entrance.
5. **Secrets:** a battery in Plant Control, a spoon in the Prison Mess, a seashell in the Harbour Master's office.

## E29 checks (final world 18)
1. **18 worlds:** Fort → Worlds shows 18 worlds; `/worlds` unlocks up to 18.
2. **Enter:** `/god`, `/worlds`, `/goto S`: the level warning, the arrival film, the region achievement. Look at the
   black spire and its beam, the crater north of it, the obelisks, floating shards and glowing cracks.
3. **Final boss:** run `/mission final_foothold`, `/mission final_eclipse`, `/mission final_origin` (each with `/skip`
   until complete; worlds 17's chain must be done first), or play them. Then `/goto OriginGate`, hold E at the spire's
   north door: The Origin appears in the crater.
4. **Travel:** Fort → Worlds → world 18 → Travel: you arrive at the Umbra Site's south entrance.
5. **Easter eggs:** the mirror in the Research Archive, the keycard in Umbra Command, the crown in the Origin Spire.

## E30 checks (weapons, bosses, egg films)
1. **Setup:** deploy, then `/god` and `/allweapons` (also unlocks every attachment).
2. **Gunsmith:** Inventory → Attachments. Pick your gun, tap Stabilizer: the bars show green (accuracy, recoil
   control) and red (aim speed, mobility) with "old → new". Tap Fit. The stabilizer appears under the barrel (first
   and third person). Try red dot, suppressor, 8x scope.
3. **Shop bars:** Armory → Weapons → tap any gun: its bars under the description. Attachments show the change on the
   gun you hold.
4. **Scope:** `/weapon LW2` and aim (right mouse / LT): round scope view, HUD hidden; stop aiming: HUD back.
5. **Drop / pick up:** X drops the gun in your hands. Hold E on it to take it back.
   With all 6 slots full you get "slots full".
6. **New guns:** `/weapon WASP`, `MAMBA`, `RAVAGER`, `WARHAMMER`, `COBALT`, `NOMAD`, `LANCER`, `DRAGOON`.
7. **Bosses:** `/boss Dynamo` (or any id): its own outline colour, glow and entrance film; the health bar takes the
   colour.
8. **Egg films:** `/secret duck` plays an egg film; `/secret crown` plays the secret ending (go to world 18 first:
   `/worlds 18`, `/goto S`).

## E31–E35 checks
1. **Travel:** open the Map → **Travel** → only unlocked worlds have a Travel button. `/worlds 3` unlocks to world 3.
2. **No stamina:** sprint for a long time: no bar, no slowdown.
3. **Cursor:** open Settings, Map, Shop, Inventory, Guide: the mouse cursor shows on each; close all: it hides.
4. **Ammo type:** the HUD shows "Gun · Ammo"; Inventory and Shop show "Uses: …".
5. **Vehicle fuel / ammo:** `/testdrive` a tank, `vfuel 0` → "out of fuel"; Rearm at a service point (costs money) or
   away from one (uses your supplies).
6. **Phone:** Device Simulator → phone: buttons 4/5/6, ⇣ drop, ! missions.
7. **Party (solo):** main menu → **Squad up** → pick Squad → Ready → Start → 5 s countdown → you deploy.
8. **Party (2 players):** Test → Clients and Servers → 2 players → Start. Player 1 creates a party, invites player 2,
   player 2 accepts, both Ready, Start. Then close player 1's window: player 2 becomes leader.
9. **Guide:** main menu → **Guide**, or pause → Guide.

## E36 checks
1. Main menu title reads "18 WORLDS: ZOMBIE SIEGE" on one line.
2. Deploy: the menu bar is under the money, top right. Press **Left Alt**: the mouse appears; click **Bag & ammo**.
3. Inventory → **Ammo**: your ammo, the limit, which guns use it. Shoot a few rounds, reopen: the number dropped.
4. Close the page: the mouse locks again (aiming works).

## E37 checks (weapon slots)
1. Scroll the mouse wheel through all slots with some empty: it skips empty ones and goes 6 → 1.
2. Buy a gun at the Armory: it appears in the first empty slot; your other guns stay.
3. With 6 guns, buy another: message "drop a gun (X)"; the slots don't change.
4. Press X (or Inventory > Weapons > Drop, or the phone drop button), then Inventory > Weapons > Equip on the new gun.

## E38 checks (vehicles)
1. Garage (Fort Sentinel) → buy a car → Deploy: it appears on a vehicle bay. Get in: the panel shows fuel and
   "[R] Refill ammo + fuel".
2. Drive until fuel is low, come back near the Garage / a bay / the helipad / an outpost, press R: fuel full, credits
   paid. Away from them, R uses your fuel canisters (buy them at the Armory as "Fuel canisters").
3. Tank (Cobra / Titan): the panel shows the cannon (shells) and hull gun ammo; R refills both.
4. Helicopter (Kestrel / Hornet): needs the flying licence (mission The Pilot); deploy puts it on the helipad.
5. Live server only: the Vehicle Testing Yard is gone. In Studio it is still there.

## E39 checks (missions)
1. Open the map: the next mission has a gold beam. Walk into it: "Mission started" and the objective at the top.
2. Studio only: admin `missionbot campaign 200` plays every main mission; the Output shows PASS / FAIL per mission.

## E40 checks (revive) — needs 2 players: Test tab → Clients and Servers → 2 players → Start
1. Player 1 lets zombies down them: the DOWNED screen shows "Wait for revive" and "Give up, return to base".
2. Wait as long as you like: no countdown, zombies cannot finish you.
3. Player 2 holds the Revive prompt on player 1 for 5 s: player 1 stands up; player 2 gets XP.
4. Down player 1 again, press Give up twice: death, respawn at the Fort / safe house, "Rejoin teammate" button.
   Press it (Left Alt frees the mouse, or Pause menu → Rejoin teammate): you arrive next to player 2.
5. Down both players: both die normally (nobody left to revive).
6. Solo in Studio: admin `downme` downs you as if a teammate were there; `downme off` ends it.

## E41 checks (crates)
1. Garage → Ammo & Fuel → Buy a Fuel can → Carry. Walk to YOUR vehicle (bought, not a test drive).
2. Hold R (ButtonX) on the "Refuel" prompt at its side: the tank fills; what is left stays in the can.
3. Try a Shell crate on a car: "does not take" message. X puts the crate away.

## E42 checks (checkpoints and missions)
1. Finish a mission: the guide says "Save at the World N checkpoint". Follow the beam, hold "Save here".
2. Leave the game, join again (published place): you start at the flag.
3. World 1 "First Horde": zombies come to the Command point; shoot them; the timer runs while the point is clear.
4. World 1 "The Abomination": step 2 marker is the switch at the Mall's door; hold Use there.

## E43 checks (underground, worlds 1–2)
1. Open the map (M): ▼ markers at Greywood Metro and Harbor; walk there, hold the prompt on the stair hut.
2. Explore: villas, ruins, ravine bridge, jungle, bunker, camp; find the green "Way up" stairs.
3. Look for the secret grates by the Hospital and the Police Station (dust rising from the ground). First use pays.
4. Missions board: "Below Greywood" (World 1) and "The Deep Mines" (World 2); the guide sends you to an entrance.
5. Ironworks: Foundry lift and Workers' Housing stairs; secret drains at the Steel Mill and Fuel Depot.
6. Tell me: is it too dark, too big/small, are there enough zombies, is the way up easy to find?

## E44 checks (beam, boss order, mini-bosses)
1. Follow the gold beam through World 1's missions; when the next one is "The Abomination" the beam turns red (☠ BOSS).
2. Settings → Interface → Objective beam: off hides the beam only.
3. Map (M): ✖ marks mini-boss lairs (two per world). Walk close: "A mini-boss wakes"; kill it for credits.
4. Underground: the jungle cavern and the Deep Mines grotto each hide a lair. Is it clear to see down there now?

## E47 quick check (5 minutes)
1. F8 > Vehicles > Marlow Sedan. Press nothing for 10 seconds: it must stay still. Drive, let go: it stops and holds.
2. Same with the Kestrel helicopter (Space = climb) and the Cobra.
3. Hold Fire until the magazine is empty and keep holding: one reload only.
4. F8 > Weapons: look at the knife, axe, launcher and flare gun.
5. Walk into the city: watch the infected limp, turn their heads and flinch when shot. Visit the airfield and the farm
   for the buses, tents and smoking wrecks.

## E48 quick check (10 minutes)
1. F8 > World > Skip all story films. F8 > Horror > world 1 > the gate. Walk in, use the prompt "Go down".
2. Follow the objective text and the gold arrow: relics, kills, seals, boss, run, hold the gate. Was any step unclear?
3. Turn the lamp on a Night Shade (worlds 1, 3...): it stops and burns. In world 5 or 10 look away from a Still One.
4. Listen: is the music right for dread / chase / boss, and is anything too loud?
5. Pause > Story: replay a film. Every line should be spoken. Switch the language to Arabic and French and repeat.
6. With a friend: both go down; both must see the boss bar, and both get the escape bonus.

## E49 quick check
1. F8 > Giants > world 1 > the tank. Shoot the giant with your rifle: "Your shots bounce off". Climb in, kill it.
2. F8 > Vehicles: drive the Tiger H1, Tiger II, Panther, TAM and Leopard. Do they feel different?

## E50 and E51 quick check
1. F8 > Places > world 1 > nest. Go into the houses, upstairs, through the broken corner. Do you get stuck anywhere?
2. Kill the whole nest. A message must say the place is clear and pay you.
3. F8 > Places > world 1 > raiders, god mode off. Fight them with cover. Is it fair? Do they feel alive?
4. F8 > Places > haven: hold Use at the fire. Two survivors follow you. Walk, drive away, come back.
5. Missions (J) > No One Left Behind: play it without test commands.
6. Drive a car and a tank over the hills. Walk through the grass at night with the lamp (F).

## E52 and E53 quick check
1. F8 > Vehicles: Sedan on the road, then over the hills. Brake, reverse, turn fast. Does the camera come back behind you?
2. Scout motorbike: it must lean and never fall over. Tiger H1: no scraping on a hill.
3. Kestrel: take off, turn, land. A normal landing must not damage it.
4. Riot-8: fire two shells, reload: two shells go in, not eight. Fire during the reload.
5. AR-X: aim, walk while aiming, sprint, reload. Do the hands stay on the gun? Try phone and gamepad too.

## E54 quick check
1. F8 > Manga: play every film. Can you read all lines in time? Try Settings > Arabic and French too.
2. Hold the skip key: one hold ends the film. Try it on a phone and with a gamepad.
3. Finish "First Horde": the landing film plays once. Play the mission again: no film.
4. Story screen: the films you have seen can be watched again.
5. Walk through the Fort: Voss, Anvil, Wrench, Okafor and Tanaka stand at their doors.

## E55 quick check
1. F8, god mode on, then the horror tab: fight three different bosses. Can you tell from the pose which attack comes?
2. Stay still in front of a boss after a full round of attacks: it goes down on one knee. Shoot it then.
3. Kill it and watch it fall.
4. Escort the camp medic: does the walk look right on stairs and slopes?

## E56 quick check
1. In a horror place: N for the goggles, F for the lamp, B for a flare. Which one do you want to use, and when?
2. Throw a flare near a group of infected: they walk to it.
3. On a phone: can you reach NV and FLARE without hitting LIGHT?
## E57 quick check
1. Let a Runner and a Walker come at you. Do the feet stay on the ground? Look at the knees and elbows.
2. Watch a gang fight from the side: gun at the shoulder, one knee down behind cover.
3. Walk an infected over a slope or a kerb: each foot finds its own height.
4. Look at bodies on the ground: arms and legs lie bent, no two the same.

## E58 quick check
1. Shoot a Walker in the legs: it limps, then crawls. Shoot another in one arm: the arm hangs.
2. F8 > Ruins > bodies: four lie in front of you, two pretend. Can you tell which before they get up?
3. Crouch to one and hold the search prompt.
4. Shoot through a wire fence at the harbour or the biolab.

## E59 quick check
1. Let an infected kill you, then go back out. Does its return scare you? Is it too strong at rank 1?
2. Kill it mostly with shots in the head, then let it win. Next time it wears an "iron face".
3. F8 > Ruins > Blood Moon: shoot some in the chest and some in the head. Watch the ground.
4. Walk through a normal night without the lamp: can you see enough?

## E61 quick check
1. Fort, plot left of the command building: rebuild the old power house (100 credits) and hammer it up.
2. F8 > Base > "building money", then choose a structure on a free plot. Is it clear what each one does?
3. F8 > Base > "everything, level 2", then "start a gate assault". Watch from the wall. Too easy or too hard?
4. F8 > Base > "wreck it all", then rebuild something.
5. With a friend: whose building stands on a plot? Can both hammer and repair?

## E62 quick check
1. Start a new game and do not ask anybody: does the card tell you what to do next?
2. Play one mission to the end. Was there a step where you did not know what to do? Write its name down.
3. Follow the gold arrows into a building. Do they lead you wrong anywhere?
4. Phone: is the card small enough and still readable?

## E63 quick check
1. F8 > Surprises: "Go there" for a world, then play it with the lever. Do you understand the task from the panel alone?
2. World 2: stand between the lever and the plate, let them come, pull. World 17: leave the red circles in time?
3. World 9: do the ribs around the thumper look like a skeleton? World 12: does the hand fit under the well's roof?
4. World 7: win it and walk around. Does the walker follow you and shoot?
5. Win the same one twice: is the second reward smaller?
6. With a friend: do both get paid?

## E64 / E65 quick check
1. TEST (F8) > Free shop: take a German tank, then another one: the vehicle is swapped. The badge says TEST MODE. Rejoin: the old progress is back.
2. Walk to a flag, hold the prompt: saved, healed, list of flags. Travel to a green one.
3. Win a world: its manga page plays after the victory film (also TEST > Manga).

## E66 - E68 quick check
1. New player: open the map (M), travel to any world. Start its first mission.
2. Let one infected hit you: about 5 health a bite. Walk away: the bleeding stops, health comes back slowly.
3. TEST (F8) > New lands: choose a world, then beacon (3 waves), balloon (shoot the lanterns), map board (follow cold / warm / hot), pier (pull when the float dives).
4. Is the way from the old part of a world to its new land easy to find?

## E69 / E70 quick check
1. Balloon: jump out over the target behind the giant. Does the parachute open in time? Is it easy to steer?
2. Watchtower: winch up, ride down. Race board: once on foot, once with a car. Is gold possible but not easy?
3. Menu > Explorer's Book: tap a stamp you do not have. Do you understand what to do?

## E71 / E72 quick check
1. TEST (F8) > New lands > Animal: walk to it slowly and feed it three times. Run at it once: does it flee?
2. Ride (Y), gallop, jump, shoot from the saddle, run into infected. Get off (Y or crouch). Is the animal's head in the way when you aim?
3. New lands > Survivor: talk, follow the arrow to the pillar of light, bring the keepsake back, do the hunt, carry the letter.
4. Phone: is the RIDE button easy to reach? With a friend: do you see each other riding?

## H. Story chapters (branch horror-transformation)
In Studio press Play and wait about 20 seconds; the police station is built behind the menu.
1. Menu > New Game > choose a free slot > Normal. Play "The Last Call" (code hints are in the papers). Then chapters 2 and 3 follow.
2. Watch for: too dark or too bright rooms, unclear goals, unfair hits, too little ammunition, sounds that are too loud.
3. Die once after using the tape recorder: you should come back beside it.
4. Menu > New Game on a used slot: it must ask twice. Load Game must show both stories.
5. Press U: over the shoulder and back.
6. Shortcuts: TEST button (F8) has buttons for the chapters; in the admin console `chapter new Hospital`, `chapter new Transmitter`, `chapter next`,
   `chapter go <mark>`, `chapter leave`.
