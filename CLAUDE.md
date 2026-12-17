# Zombie Apocalypse Roblox Project

## Architecture

- Use Rojo to synchronize Luau source files into Roblox Studio.
- Put shared modules and public types in `src/ReplicatedStorage`.
- Put authoritative game logic in `src/ServerScriptService`.
- Put server-only configuration and templates in `src/ServerStorage`.
- Put LocalScripts and client modules in `src/StarterPlayer/StarterPlayerScripts`.
- Put UI scripts and UI source in `src/StarterGui`.

## Development rules

- Use Luau with strict typing where practical.
- Keep client code limited to input, camera, UI, prediction, and presentation.
- Keep authoritative state, validation, payouts, and spawning on the server.
- Use `Remotes` in `ReplicatedStorage` only for explicit client/server communication.
- Do not invent asset IDs or 3D assets that are not already in the project.
- After changes, verify the mapped files and run `rojo build default.project.json -o ZombieApocalypse.rbxlx`.
- Preserve the existing project structure and avoid overwriting generated configuration blindly.

## Task Force Echo rules (from the master prompt; see docs/ARCHITECTURE.md and docs/ROADMAP.md)

- Game: "TASK FORCE ECHO", first-person co-op zombie survival. Extended bible in `docs/` wins over the original design. Log ambiguities in `docs/DECISIONS.md`, don't ask unless blocked.
- `--!strict` in every Luau module (supersedes "where practical" above).
- Server authoritative: client sends intent only; server validates ownership, cooldowns, ammo, range, raycast LOS, price, level. Rate-limit every remote.
- Data-driven: all balance values live in typed Config modules in `ReplicatedStorage/Shared/Config`. No magic numbers.
- Service/Controller pattern with Init/Start/Destroy lifecycle, single bootstrap per side, one responsibility per module, Trove/Janitor cleanup, no global state.
- Perf budgets: ~30 active zombies, staggered/LOD'd AI, pooled VFX, vehicles <400 parts, viewmodels <150, zombies <60, props <40.
- Mobile + PC + gamepad; localization keys only (en/ar/fr), no hardcoded UI text.
- Models: procedural ModelFactory first, Blender scripts second, ASSET_MANIFEST.md always; load MeshId from Config when present. Never invent asset IDs.
- All weapon/vehicle numbers are fictional; no real-world weapon instructions.
- Work in phases (docs/ROADMAP.md). After each phase: lint + tests, update docs, commit, STOP and report (built / how to test in Studio / known issues / next phase).
