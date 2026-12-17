# Audio and VFX

- **Audio:** dynamic music with layered stems (Safe, Exploration, Tension, Combat, Boss, Night), per-zone ambience, positional audio with occlusion-lite (muffle through walls), weapon sound sets with distance falloff and indoor/outdoor reverb zones, infected vocalization sets, radio chatter, UI sounds. Add Config entries for Sound IDs with placeholders; list every required sound in ASSET_MANIFEST.md.
- **VFX:** pooled muzzle flashes, tracers, impact particles per material, blood-alternative (neutral dark splatter toggle; default stylized), explosion kit, smoke, fire, toxic cloud, rotor wash, dust trails, rain/fog/storm, lightning, night volumetric feel (Atmosphere + ColorCorrection + Bloom), light-flicker events.
- **Day/night & weather:** 30-minute cycle (20 day / 10 night) server-driven, lighting presets per time and zone, weather states (Clear, Rain, Fog, Storm) with cheap effects; weather affects visibility and noise slightly (rain masks footsteps).
