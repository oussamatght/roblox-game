# Game Design: Systems

> Seeded from the extended design bible (propmnt.md). Where this conflicts with docs/ORIGINAL_DESIGN.md, this file wins.

- **Player stats:** Health, Armor (plates), Stamina, Weight/Encumbrance (light inventory limits), Noise level, Visibility. No hunger/thirst in v1 (optional "Hardcore" mode later).
- **Downed/revive:** downed state (crawl, pistol, 45s bleed-out), revive by teammates (hold interact), self-revive item (rare), medics revive faster; respawn at Fort Sentinel with a small credit penalty only (no item loss on death in normal mode).
- **Classes/Specializations (soft, switchable at base):** Assault, Medic, Engineer, Marksman, Pilot, Heavy. Each has a skill tree (3 branches × 5 tiers) with fictional bonuses (e.g., Engineer: faster repairs, deploy sentry; Medic: faster revive, heal aura; Marksman: steadier aim, noise reduction; Pilot: fuel efficiency, assist; Heavy: ammo capacity, armor).
- **Base upgrades (Fort Sentinel tech tree):** armory tiers, garage slots, medical tier, radio range, defenses, workshop crafting, firing range challenges, mess hall buffs. Funded with credits + salvage + tokens.
- **Crafting/Salvage:** salvage unused weapons and parts into Scrap and Components; craft ammo, medkits, repair kits, attachments, and limited-time buffs at the Workshop.
- **Loot:** container types (crate, locker, safe, ammo box, medical cabinet, vehicle trunk), rarity tables per zone, "ECHO-marked" loot that only respawns on events, loot visual feedback (glint), contested loot prevention (instanced to the player who opens it in co-op, to reduce toxicity).
- **Events (data-driven Event Director):** Horde, Supply Drop, Survivor Distress, Convoy Under Attack, Night Outbreak, Research Alert, Radio Interference (compass jammed), Toxic Fog, Blackout (power loss, flashlights only), Boss Roaming, Dam Breach (post-game). Events announce via radio, mark on map, expire, and reward by contribution.
- **Reputation:** with Fort Sentinel factions (Command, Armory, Garage, Medical, Pilots) unlocking exclusive items/missions.
