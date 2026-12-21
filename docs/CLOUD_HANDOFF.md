# Cloud/Agent Handoff — 20-world overhaul

## Purpose

This file is the resume marker for Claude or another coding agent. Do not restart the project. Continue from the last
verified phase below and preserve this repository's existing working systems.

## User instruction

Work world by world. Do not turn this into 20 decorative copies. Each phase must end with: Rojo build, validation,
tests, documentation, and an explicit phase report.

## Resume point

- **Last checkpoint:** 20-world campaign architecture started.
- **Server/UI checkpoint:** campaign catalog remotes, server-authoritative boss completion hook, and Worlds pause screen added.
- **Confirmed boss mappings:** 1 Abomination, 2 and 4 intentionally not auto-mapped until source-of-truth boss/zone mappings are verified, 3 IronJuggernaut, 5 FrozenBeast, 6 TheScreamer, 7 Leviathan, 8 QuarryColossus.
- **Built in this checkpoint:**
  - `Shared.Config.WorldProgression`: catalog of worlds 1-20, existing 1-8 marked built, 9-20 marked planned.
  - `Shared.Logic.WorldProgression`: pure sequential unlock/completion rules.
  - Profile default: `story.worlds` with world 1 unlocked.
  - World progression unit test skeleton.
  - Server WorldProgressionService applies confirmed boss defeats and unlocks the next world.
  - WorldCatalog/WorldProgressionRequest remotes and a Worlds screen show server availability.
- **Not claimed complete:** worlds 9-20 have no maps, missions, bosses, cinematics, or save/server enforcement yet. Worlds 2/4 need exact in-project boss mapping verification before automatic completion.
- **Not implemented in this checkpoint:** asset MCP discovery, vehicle/aircraft fixes, cinematics, 20 unique maps.

## Required next phase

1. Run/inspect Studio unit specs and resolve the campaign/world boot dependencies.
2. Verify exact World 2/4 boss-to-zone mappings from live content, then add confirmed `bossId` values.
3. Add next unlock requirements/objectives to the Worlds screen.
4. Begin World 9 only after server unlock/replay rules pass Studio tests.
5. Build World 9 as one original playable region, then missions/boss/cinematic/puzzles and test it.
6. Repeat for Worlds 10-20.

## Critical constraints

- Do not publish/push/commit to GitHub.
- Do not invent Roblox asset IDs.
- Preserve dirty/untracked work already in the repository; inspect diffs before editing.
- Use only verified Creator Store/licensed assets and record source/license/attribution.
- Planned worlds are locked until a server-validated prior-world boss completion.
- Cars/tanks cannot bypass locked worlds; aircraft/heli travel only to unlocked destinations.
- No client-trusted rewards, ammunition, currency or unlocks.

## Validation commands

Run from the project root:

- `& "$env:USERPROFILE\.rokit\bin\rojo.exe" build default.project.json -o ZombieApocalypse.rbxlx`
- `& "$env:USERPROFILE\.rokit\bin\selene.exe` on changed Luau files
- `python tools/check_utf8.py`
- `python tools/static_check.py`
- `powershell -ExecutionPolicy Bypass -File tools/validate.ps1`

Studio unit specs and playtests remain required; do not substitute static checks for in-Studio behavior.

## Claude resume prompt

Continue this 20-world overhaul from `docs/CLOUD_HANDOFF.md`. Treat [WorldProgression config](../src/ReplicatedStorage/Shared/Config/WorldProgression.luau)
and [WorldProgression logic](../src/ReplicatedStorage/Shared/Logic/WorldProgression.luau) as the campaign checkpoint,
not as completed world content. Audit the dirty worktree first, preserve unrelated changes, fix server-authoritative
unlocking and World 9 as the next phase, and report exactly what remains. Improve on this implementation but do not
delete working systems or push/commit.
