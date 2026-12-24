# TESTING

- Static: `powershell -File tools/validate.ps1` (utf8, static_check, rojo build+sourcemap, selene, stylua advisory).
- Unit: specs in `src/ServerStorage/Tests`; they run automatically at server boot (`[Boot] unit tests: N passed`). Last result in Studio: **174 passed, 0 failed** (2026-12-18, E18). End-to-end manual test: docs/PLAYTEST.md. Before publishing, also run `python tools/release_check.py` (exit 1 = blockers).
- Playtest checklist: spawn -> tutorial -> range -> walk out of Fort (zombies spawn) -> Radio Room -> missions -> vehicles (Garage) -> boss.
- Teleport testing: AntiExploit rejects instant teleports; move in <=40-stud steps per second or use `AntiExploit.exempt`.

## E39–E40 (2026-12-21)
- Unit tests at boot: **257 passed, 0 failed** (Studio).
- Mission bot (Studio, admin `missionbot campaign 200`, then `missionbot side`): every main mission of worlds 1–18
  PASS (54/54); side missions 10/11 PASS (clear_downtown failed on the full zombie cap, fixed by Balance.cull; not
  re-run after the fix). Rescue is simulated.
- Revive (Studio, solo with admin `downme`): downed screen shows Wait / Give up with a free mouse; Give up asks for
  a second press; after giving up: death, respawn at the Fort after 6 s, "Rejoin teammate (600s)" button; rejoin
  answers "none" when alone; `downme off` (nobody left) kills the downed player normally. Zombies did not hit a
  downed player.
- Not tested: revive and rejoin with 2 players (use Studio Test → Clients and Servers → 2 players).

## E41–E42 (2026-12-21)
- Unit tests at boot: **271 passed, 0 failed** (Studio).
- Crates (Studio, admin): buy refused 205 studs from the Garage, allowed at 6; carry refused while seated; carried
  crate shown in hand with the hint; load with nothing in hand → "needCrate"; 26 studs from the car → refused; shell
  crate in a car → "wrongKind"; fuel can into a half-empty car → filled 30, 10 left in the can; again → "full".
- Mission wipe (Studio): `die` during Lost Signal → "mission waits" notice, the run stays, no failure.
- Checkpoints (Studio): 18 flags built on open ground; guide line "Save at the World 1 checkpoint"; use from far
  refused; use at the flag saves (world 1) and the guide moves to the next mission; dying in World 1 respawned at the
  flag.
- First Horde (Studio, god mode, killing every 10 s): zombies reached the point, the timer stopped while they were
  there, the mission completed (95 s).
- The Abomination step 2 now targets the switch at the Mall door (-75, 475) instead of the Mall centre.
- Mission bot after E42 (Studio, `missionbot campaign 200` then `missionbot side`): the whole campaign of worlds
  1–18 played through with checkpoints used after missions: **78 PASS, 0 FAIL** ("no next step": all worlds done);
  side missions **11/11 PASS** (clear_downtown passes now). The bot kills waves with server damage and simulates
  rescue; it does not hold prompts.

## E43 (2026-12-21)
- Unit tests at boot: **278 passed, 0 failed** (Studio), including Underworld43.spec (7).
- Build: "underworld built (2173 parts)"; UnderworldService started without errors.
- Entrances (Studio, admin `uwgo` + `uwuse`): all 8 entrances take you to their cavern (4 Greywood, 4 Ironworks);
  4 secret grates → "secret found 1..4 / 4", the second use of a grate pays nothing; the way up returns to the
  nearest open entrance on the surface; Ironworks refused while World 2 was locked ("world.locked").
- Zombies: 25 s after arriving in the villas cavern, 19 of 23 live zombies were underground near the player.
- Mission bot `missionbot side`: **13/13 PASS** (og_expedition, dm_expedition included), 0 fail, 3 warnings (test
  profile level / locked worlds, simulated winch — same as before E43).
- Client: map shows 4 ▼ entrances (secrets hidden); guide for OGJungle / OGBunker / DMVault points at an entrance;
  ~2,500 underground parts streamed near the player, physics 60 fps.
- Look: Edit-mode preview screenshots of villas, ravine, jungle, ruins, mine gallery, caves (sky leaks at angled
  tunnel mouths fixed; jungle and caves lit brighter).

## E44 (2026-12-21)
- Unit tests at boot: **283 passed, 0 failed** (Studio), including Guidance44.spec (5): mission order in all 18
  worlds ending in the boss, beam config, 38 lairs (own mini-boss, place in its world, not a mission place), text.
- Lairs (Studio, all worlds unlocked, `mbgo` each lair): **38 / 38 woke** their mini-boss; no server errors; the
  Deep Mines grotto mini-boss stands on the cavern floor (0.4 studs above it).
- Rewards: first kill of the Office lair (GreyButcher) → "+500 credits"; after reset, second kill → "+200"; lair
  "resting" after a kill, wakes again after reset when a player is near.
- Beam (Studio, client state): free roam gold "◆ 182m"; Abomination mission step 1 gold; boss step red "☠ BOSS · 431m"
  and the guide line starts with ☠; Objective beam setting off → beam hidden, guide line kept.
- Underground atmosphere: density 0.05, haze 0 in the Deep Mines grotto.

## E45 (2026-12-22)
- Device Simulator (Samsung Galaxy A06 landscape): before = owner's bug reproduced (menu column over the touch
  buttons, slots 1–6 doubled, guide line off-screen, ⌖ ⇣ boxes, menu title cut). After: no overlaps between the
  touch cluster, row, wallet, ammo, weapon bar and guide line; main menu fits; Map page opens and fits.
- PC (no device): menu column back, no touch buttons, weapon bar as before. Unit tests 283/283, no client errors.
- E45 walk fix (Device Simulator, Samsung Galaxy A06): holding the thumbstick forward 2.5 s moved the character 47 studs (z 150 -> 103).

## E46 (2026-12-23)
- Offline only: stylua, selene (0 errors), static_check, check_utf8, validate.ps1 ALL GATES PASSED, rojo build OK.
  New spec PublicTest46.spec (public commands limited to weapon/vehicle/ammo with cooldowns; names for every vehicle
  and weapon). Not run in Studio yet (Studio not connected).
- To test: Studio cannot show the public panel (Studio players are admins). Set Balance.adminIds empty and, in
  AdminService.allowed, temporarily return false, or test on the live server with a non-admin account: the TEST
  button shows 2 tabs (Vehicles, Weapons); a vehicle spawns and seats you; a weapon goes in your hands; pressing the
  same vehicle twice within 8 s shows the "Wait" message; /money etc. do nothing.
- Studio (cloud place 74079666426418, Rojo synced): first Play showed "Script timeout" (MayhemService line 587) and
  only 48 of 71 services started. After the Lifecycle fix: 71/71 started, "boot complete", unit tests 285/285.
- Public panel (player set to Tester=false, PublicTester=true): F8 opens exactly 2 tabs, Vehicles (15 incl. Old
  Margaret) and Weapons. The vehicle request seated the player in TITAN_1; the weapon request answered
  "KODIAK in hand". The server cooldown path was not exercised (Studio players always pass the admin check).
  Clicking the on-screen TEST button with a locked first-person mouse fires the gun instead; F8 works on PC.

## E47 (2026-12-24)
- Unit tests in Studio: 293 passed, 0 failed (new Fixes47.spec). tools/validate.ps1 gates pass.
- Seated, no keys, 3-4 s (studs moved): SEDAN 0.04, COBRA 0.00, KESTREL 0.00, TITAN 0.00, BASTION 0.04.
  Before the spring fix SEDAN reached 25 studs/s. COBRA with W held: 34 studs/s; 0.08 studs moved after release.
- Fire held on the HORNET: 32 -> 0, one reload (reserve 96 -> 64), 32 -> 0, one reload (64 -> 32).
- World 1: walkers, runners and crawlers go Alert -> Chase -> Attack and speed up gradually; no script errors.
