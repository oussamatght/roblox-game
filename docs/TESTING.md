# TESTING

- Static: `powershell -File tools/validate.ps1` (utf8, static_check, rojo build+sourcemap, selene, stylua advisory).
- Unit: specs in `src/ServerStorage/Tests`; they run automatically at server boot (`[Boot] unit tests: N passed`). Last result in Studio: **174 passed, 0 failed** (2026-12-18, E18). End-to-end manual test: docs/PLAYTEST.md. Before publishing, also run `python tools/release_check.py` (exit 1 = blockers).
- Playtest checklist: spawn -> tutorial -> range -> walk out of Fort (zombies spawn) -> Radio Room -> missions -> vehicles (Garage) -> boss.
- Teleport testing: AntiExploit rejects instant teleports; move in <=40-stud steps per second or use `AntiExploit.exempt`.
