# Decisions
- 2026-12-17: Extended bible wins over the original design on conflict (per master prompt).
- 2026-12-17: Existing Rojo scaffold (default.project.json, src/* READMEs, rokit rojo 7.7.1) is preserved and extended, not replaced.
- 2026-12-17: Wally `Packages/` is not mapped in default.project.json until `wally install` exists, so `rojo build` keeps working. Phase 0 adds the mapping with the packages.
- 2026-12-17: docs/ORIGINAL_DESIGN.md is missing from the repo (user to provide); docs are seeded from the bible only.
- 2026-12-17: Existing CLAUDE.md rules kept; "strict typing where practical" tightened to --!strict in every module per the bible.
- 2026-12-17: No Roblox Studio MCP is connected; world/models will be generated as Luau code synced by Rojo.
