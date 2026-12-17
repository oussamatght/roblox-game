# Test Plan
- Unit tests (Jest-Lua/TestEZ) for pure logic: damage, ammo, economy, loot rolls, XP curve, mission state machines, DataService migrations. Mirrored under tests/.
- Lint gates: stylua --check, selene.
- Config validation: tools/validate_configs.luau.
- Exploit tests per remote (rate limit, bad args, range, ammo, fire rate, vehicle speed).
- Perf: 30 active infected within server frame budget; mobile 60 FPS target at Low/Medium.
- Manual Studio playtest steps are recorded per phase in the phase report.
