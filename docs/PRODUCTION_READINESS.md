# PRODUCTION READINESS: 18 WORLDS: ZOMBIE SIEGE

Date: 2026-12-21 (after phases E31–E35). Nothing has been published, uploaded or made public.

Status words:
- **PASS**: checked with evidence (a Studio playtest or a unit test that runs at every boot).
- **FAIL**: checked and not good enough yet.
- **BLOCKED**: can't be checked in Studio by me; it needs a published game, real players or a real phone.
- **NOT IMPLEMENTED**: not built.

Evidence used: the unit tests at boot (245 passed, 0 failed), `tools/validate.ps1` (all gates), playtests in Roblox
Studio on 2026-12-21 (one player).

## 1. Multiplayer and parties
| Item | Status | Evidence / note |
|---|---|---|
| Duo 2 / Squad 4 / Elite 6 modes, lobby screen | PASS (1 player) | Studio: mode cards, Squad lobby 1/4 with avatar, Ready, Start |
| Ready check + 5 s countdown + launch | PASS (1 player) | Studio: countdown, launched into world 1, intro film |
| Invite a player in the same server, accept / decline, kick | BLOCKED | Needs 2 clients (Test → Clients and Servers); logic unit-tested (Party33.spec) |
| Invite a Roblox friend (game invite with party code) | BLOCKED | SocialService prompts don't work in Studio |
| Launch into a private reserved server (TeleportService) | BLOCKED | Teleports don't work in Studio; in Studio the party stays in the same server |
| Matchmaking across servers (MemoryStore) | BLOCKED | Live only; matching inside one server is unit-tested |
| Leader leaves → next member leads, session goes on | PASS (unit test) / BLOCKED (real) | Party33.spec handoff tests |
| Disconnect → 3 min to come back to the same slot | PASS (unit test) / BLOCKED (real) | Party33.spec reconnect tests |
| Rejoin offer after a crash (other server) | BLOCKED | Needs a live game (MemoryStore + teleport) |
| A friend joins with their own save data | PASS by design / BLOCKED (real) | Each player loads their own profile; party worlds = worlds every member unlocked (DECISIONS) |
| Difficulty by party size (Duo ≠ Squad 6) | PASS (unit test) / BLOCKED (2+ players) | Config/Party.scaling; boss spawned solo had TeamScale 1 |
| At least 6 players per server | NOT IMPLEMENTED in files | Set **Max Players** to 6 or more in Game Settings → Places (Rojo can't set it) |

## 2. Gameplay requests from this round
| Item | Status | Evidence |
|---|---|---|
| Travel only to unlocked worlds, also from the map | PASS | Map → Travel: world 1 Travel, world 2+ LOCKED; server refuses WorldTravel(2) "locked" |
| No stamina / tired bar | PASS | Bar hidden, sprint never drains |
| Cursor visible on pages | PASS | Map open: cursor shown, mouse free |
| Every vehicle can be refuelled / rearmed with R | PASS | E38: unarmed car refuelled 5 % → 99 % for 57 credits in Studio |
| Each weapon says its ammo | PASS | HUD "Hornet · Light ammo", Shop / Inventory "Uses" line |
| Vehicles need ammo and fuel | PASS | Out-of-fuel message, rearm at the Fort charged 180, field rearm used supplies |
| Phone buttons (slots 4–6, drop, missions) | BLOCKED | Built and unit-tested; not seen in the Device Simulator |
| Gamepad reaches every screen | PASS (unit test) | Controls32.spec; no real controller tested |
| In-game Guide | PASS (boot + text test) | Every guide line exists in en / ar / fr |

## 3. Security (anti-cheat)
| Item | Status | Evidence |
|---|---|---|
| Every remote validated and rate-limited | PASS | Net/Server wrapper (types + RateLimiter per player per remote); static_check counts 141 remotes |
| Money: server spends, client never sets | PASS | ShopService checks price, level, world, then `econ.spend` |
| Weapons: fire rate, ammo, range, line of sight on the server | PASS | WeaponService schedules shots, raycasts on the server |
| Damage done by the server only | PASS | Clients send intent; VitalsService / WeaponService apply damage |
| Speed / teleport checks | PASS | AntiExploitService reports speed and teleport; travel and vehicles are exempt for a short time |
| Locked worlds refused on foot, by vehicle and by teleport | PASS | Studio (earlier phases) + E31 |
| Admin commands | PASS | Studio only, or user ids in `Balance.adminIds` (empty) |
| Test vehicle fleet | PASS | Studio-only (`testFleet.studioOnly = true`) |
| Free vehicles at the testYard | PASS | Studio-only since E38 (`testYard.studioOnly = true`); unit test Release38.spec |

## 4. Saving (DataStore)
| Item | Status | Evidence |
|---|---|---|
| Profiles with UpdateAsync, retries with back-off | PASS (code + tests) | ProfileStore |
| Session lock (no two servers write one save) | PASS (code) | 360 s stale time, 8 retries (Balance.sessionLock) |
| A failed load never overwrites the save | PASS (code) | A temporary profile is used, not saved |
| Data checked and size-limited; migrations | PASS (unit tests) | ProfileSchema specs |
| Real DataStore saving | BLOCKED | Studio uses a temporary profile; needs a published place with API access on |

## 5. Performance
| Item | Status | Evidence |
|---|---|---|
| Server frame at the Fort, few zombies | PASS | 17.5 ms in Studio |
| Server frame with 34 zombies (budget 22 ms) | PASS (Studio) | E38: 16.7–20.4 ms over 7 samples with 34 zombies at the Hospital. The earlier 27–35 ms was the spawn burst. Script cost ~40 ms per second in total (ZombieAI 25.7 ms/s) via `perfsys` |
| World parts | WARN | ~47,600 parts; streaming is on |
| Phone performance | BLOCKED | Not tested on a real phone |

Still to do: measure on a live server with real players (Developer Console → Server Stats).

## 6. Content and assets
| Item | Status | Note |
|---|---|---|
| Asset ids | PASS (policy) | No invented ids; ids come from the owner's uploads or Studio-generated meshes (docs/ASSET_MANIFEST.md) |
| Audio | See Config/Audio | 47 sound ids set from the game's own sound files uploaded to the owner's account |
| Placeholder art | Known | Procedural models are labelled PLACEHOLDER (KNOWN_ISSUES) |
| Dev-only content | PASS | Test panel and admin gated; unit tests kept in ServerStorage (never sent to clients) |

## 7. Steps before release (owner)
1. Name chosen: 18 Worlds: Zombie Siege. Set it on the Roblox page; make the icon and 6 thumbnails.
2. Game Settings: Max Players 6+, API access (DataStore) on, Allow HTTP not needed.
3. Fill in the Experience Questionnaire (maturity rating: violence against zombies).
4. Publish to a **private** test place; run the 2–6 player tests in section 1 with friends.
5. Check server performance on the live test place (Developer Console).
6. Only then make the game public. **I will not publish or change visibility without your approval.**
