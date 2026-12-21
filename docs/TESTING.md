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
