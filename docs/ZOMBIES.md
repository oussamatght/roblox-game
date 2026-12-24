# Infected

> Seeded from the extended design bible (propmnt.md). Where this conflicts with docs/ORIGINAL_DESIGN.md, this file wins.

Base eight from the original design plus new types (all with distinct silhouette, sound, tell and counter):
- Walker, Runner, Brute, Armored Infected, Toxic, Screamer, Abomination (boss), AEGIS Prototype (final boss).
- **New:** Crawler (low profile, hits legs), Leaper (pounce, telegraphed), Spitter (acid ranged, creates area denial), Bloater (explodes into toxic cloud, chain reactions), Juggernaut (mini-boss, armor weak points), Stalker (night-only, ambusher, avoids light), Choir Conductor (elite: buffs nearby infected, killing it breaks coordination), Mimic (lures with fake survivor voice; counters: don't follow cries).
- **AI:** state machine (Idle, Wander, Investigate noise, Alert, Chase, Attack, Stunned, Flee/Retreat for Stalker, Special, Dead). Perception: sight cone, hearing (gunshots, vehicles, sprinting, suppressed shots reduce radius), light attraction at night, memory of last seen position. Group behavior: horde flow field, flanking for Runners, role-based coordination near Choir Conductors. Pathfinding with PathfindingService + modifiers + blocked-path handling + jump links; fall back to direct steering when no path; distance-based LOD on tick rate; sleeping when no player within range.
- **Bosses:**
  - *Abomination* (Greywood Mall): 3 phases (charge, ground slam with shockwave, summon horde); weak points; arena hazards.
  - *Juggernaut* (Ironworks): armor plates break in sequence; use heavy rounds or vehicles.
  - *Choir Chamber Guardian* (AEGIS Sublevel 4): multiple Conductors; sonic pulses; interrupt mechanic.
  - *The Prototype / Lena* (Sublevel 5): 3 phases; phase 1 speed/agility, phase 2 Choir-summons and sound weapon, phase 3 the radio voice SIGNAL helps players; the ending vote follows.
- **Difficulty scaling:** dynamic director ("Echo Director"): adapts spawn pressure to team strength, time since last combat, ammo status, and mission stage to keep tension cycles (build-up, peak, relief). Difficulty modes: Recruit, Operator, Veteran, Nightmare (rewards scale).

## Movement (E47)
- Look: `Shared/Logic/CreaturePose` (pure) posed by ZombieAnimController. Server walk: `AI.pace`, `AI.weave`,
  `AI.buildUp` in Shared/Logic/ZombieAI. All values: Config/Balance `zombieMotion`.
