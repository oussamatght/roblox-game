# Architecture

## Engineering rules
1. SERVER AUTHORITATIVE. The client sends intent only (fire, reload, interact, buy, enter vehicle). The server
   validates everything: ownership, cooldowns, ammo, range, line of sight (raycast), vehicle state, price,
   level requirement, distance to shop/NPC. Rate-limit every RemoteEvent/RemoteFunction. Never trust client
   damage, client currency, client position for hit validation beyond a tolerance window (lag compensation
   with a short server-side position history).
2. DATA-DRIVEN. All weapons, ammo, zombies, vehicles, items, missions, shops, XP curves, loot tables and balance
   numbers live in typed Config modules (ReplicatedStorage/Shared/Config). No magic numbers in logic scripts.
3. ARCHITECTURE. Service/Controller pattern. Server: Services in ServerScriptService/Server/Services, loaded by a
   single bootstrap with dependency ordering and lifecycle (Init, Start, Destroy). Client: Controllers with the same
   lifecycle. Shared: Types, Util, Net (typed remote wrapper), Signal, Localization. One responsibility per module.
   No giant scripts. No global state. Use Janitor/Trove for cleanup everywhere.
4. PERFORMANCE BUDGETS (enforce and document): StreamingEnabled with instance streaming on; max ~30 active
   zombies per server by default (configurable, dynamic by player count and server frame time); zombie AI ticks
   staggered and distance-LOD'd; far zombies sleep; pooled projectiles/VFX/sounds; no per-frame
   FindFirstChild/GetChildren scans; no Humanoid-heavy rigs where simple AnimationController rigs work; each
   vehicle < 400 parts, each weapon viewmodel < 150 parts, each zombie < 60 parts, each prop < 40 parts;
   CollisionFidelity Box/Hull on everything that is not walked on; Anchored by default for static map.
   Target 60 FPS on mid-range phones at Low/Medium graphics, 30+ on weak devices.
5. MOBILE FIRST + PC + GAMEPAD. All controls rebindable on PC. Touch UI for move/aim/shoot/reload/interact,
   vehicle and helicopter controls. Safe-area aware responsive UI.
6. SECURITY / ANTI-EXPLOIT. Validate on the server, sanity-check speeds/teleports, ammo counts, fire rate,
   hit distance and angle, damage per hit, vehicle velocity. Log suspicious events. Session-locked data.
7. DATA SAFETY. DataStore wrapper with session locking, retry with exponential backoff, UpdateAsync, versioned
   schema + migrations, autosave, BindToClose save, and graceful fallback. Separate "profile" (level, XP, credits,
   unlocks, stats, settings) from "world" state (never persisted per-player).
8. QUALITY GATES. Run stylua + selene before every commit. Write unit tests for pure logic (damage, ammo,
   economy, loot rolls, XP curve, mission state machines, DataService migrations). Add a debug/admin console
   (Studio + allowed UserIds only) to spawn zombies, vehicles, give credits, skip time, trigger events.
9. FICTIONAL BALANCE. All weapon/vehicle/ammo values are fictional gameplay numbers. Do not model real-world
   weapon performance or give real-world technical instructions. Use fictional names for everything.
10. WORK STYLE. Work in vertical slices. After each phase: run linters/tests, update docs and ROADMAP.md,
    commit with a clear message, then STOP and give me: what was built, how to test it in Studio (exact steps),
    known issues, and the next phase suggestion. If something is ambiguous, pick the sensible default, record it in
    docs/DECISIONS.md, and continue. Do not ask me questions unless truly blocked.

## Project structure
```
TaskForceEcho/
├── CLAUDE.md
├── README.md
├── default.project.json
├── rokit.toml
├── wally.toml
├── stylua.toml
├── selene.toml
├── .github/workflows/ci.yml            (lint + tests)
├── docs/ (GAME_DESIGN, STORY, WORLD_DESIGN, WEAPONS, VEHICLES, ZOMBIES, ECONOMY, ARCHITECTURE,
│         ASSET_MANIFEST, AUDIO, UI_UX, TEST_PLAN, ROADMAP, DECISIONS, CODEX_LORE, LOCALIZATION)
├── assets_src/ (meshes, textures, audio briefs — exports from Blender go here)
├── tools/
│   ├── blender/ (generate_weapons.py, generate_vehicles.py, generate_props.py, README.md)
│   ├── economy_sim.py
│   └── validate_configs.luau
├── tests/ (unit tests mirrored to src structure)
└── src/
    ├── ReplicatedStorage/Shared/
    │   ├── Config/ (Weapons, Ammo, Attachments, Zombies, Vehicles, Helicopters, Items, LootTables,
    │   │            Missions, Events, Shops, Progression, Skills, Zones, Weather, Audio, Balance)
    │   ├── Types/  Util/  Net/  Signals/  Localization/ (en, ar, fr)
    ├── ServerScriptService/Server/
    │   ├── Bootstrap.server.luau
    │   └── Services/ (PlayerService, DataService, CombatService, WeaponService, AmmoService,
    │       InventoryService, ZombieService, ZombieAIService, SpawnDirectorService, LootService,
    │       VehicleService, TankService, HelicopterService, MissionService, EventService,
    │       SquadService, ReviveService, EconomyService, ShopService, ProgressionService,
    │       SkillService, StoryService, NPCService, CutsceneService, DayNightService, WeatherService,
    │       AudioService, AntiExploitService, AnalyticsService, AdminService, CodexService)
    ├── ServerStorage/
    │   ├── ModelFactory/ (Palette, Kits, Weapons, Vehicles, Helicopters, Buildings, Props, Zombies, NPCs)
    │   └── WorldChunks/ (ZoneA … ZoneG generated or imported)
    ├── StarterPlayer/StarterPlayerScripts/Client/
    │   ├── Bootstrap.client.luau
    │   └── Controllers/ (InputController, CameraController, ViewmodelController, WeaponController,
    │       HUDController, UIController, VehicleController, HelicopterController, AudioController, MixController (E17: Audio API mixer, Shared/Audio/Mix), FortLifeController (E18: Fort residents),
    │       VFXController, MapController, SquadController, SettingsController, TutorialController,
    │       LocalizationController, AccessibilityController, CutsceneController)
    └── StarterGui/ (UI built from code components: Button, Panel, ListView, Tooltip, Toast, Modal, Tabs)
```
