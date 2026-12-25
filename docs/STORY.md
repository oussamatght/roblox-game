# Story Bible

> Seeded from the extended design bible (propmnt.md). Where this conflicts with docs/ORIGINAL_DESIGN.md, this file wins.

**Tone:** grounded military thriller + survival horror. Hope under pressure. Humor from soldiers, never from cruelty. Dark, but not gore-focused (stylized, non-graphic, suitable for Roblox's audience).

### Backstory (2032)
AEGIS Biotechnologies built "Project LAZARUS", a cellular-repair therapy meant to help patients recover from terminal injuries and diseases. The lead researcher, Dr. Mira Kessler, discovered the therapy was not repairing cells; it was *networking* them: the treated tissue began to broadcast and receive a faint biochemical signal. The more subjects were treated, the stronger the "Choir" (internal name for the network) became.

Facility director **Victor Halvorsen** hid the finding, accelerated human trials and, when Dr. Kessler tried to shut the project down, ordered a "controlled containment test" in which Sublevel 4 was deliberately breached to prove the Choir could be *directed*. It could not. The infection spread through Greywood within 48 hours. AEGIS then used its government contracts to declare a quarantine and silence the region, while secretly trying to retrieve "the Prototype" (Patient 0, Halvorsen's own daughter, **Lena Halvorsen**, who volunteered for the first trial).

### The infected ("the Hollow")
The infected are not mindless: they are *tuned* to the Choir. Loud noises and light draw them; the stronger the Choir signal in an area, the more coordinated they become. Screamers are "amplifiers". The Prototype is the "conductor".

### Task Force ECHO
International rescue-and-containment unit, 5 nations, sent in after 6 weeks of silence. Callsign: **ECHO**. Players are ECHO operators (customizable, no fixed identity), part of "Echo Squads" of up to 8 players per server.

### Key characters
- **Colonel Elena Voss** — Fort Sentinel commander. Calm, scarred by a previous failed evacuation. Gives main missions. Secretly keeps a list of names of everyone she could not save.
- **Dr. Mira Kessler** — AEGIS scientist rescued in Chapter 2. Guilt-ridden, brilliant, the only one who understands the Choir. Provides the cure research thread.
- **Sgt. Marcus "Anvil" Brooks** — Armorer. Gruff, generous, hates waste. Runs the Armory, gives weapon-related side missions.
- **Cpl. Dmitri "Wrench" Volkov** — Chief mechanic. Runs the Garage, obsessed with restoring the tank "Old Margaret" (a recoverable legendary vehicle).
- **Lt. Yuki Tanaka** — Pilot. Cocky, loyal. Raven Airfield storyline; teaches helicopter licensing.
- **Dr. Amara Okafor** — Field medic, runs the Medical Center, secretly keeps a diary of patients as audio logs.
- **"SIGNAL"** — an unknown radio voice that guides players through the Dead City. Reveal (Chapter 4): it is Lena Halvorsen's remaining human consciousness fighting the Choir from inside AEGIS.
- **Victor Halvorsen** — main antagonist; appears via recorded logs and in the final confrontation in Chapter 5.
- **The Prototype (Lena)** — endgame boss, tragic. Boss fight has 3 phases and an emotional resolution.
- **Black Ledger** — AEGIS private security remnant (non-infected hostile drones/turrets only in the facility; no PvP).

### Chapters (release gradually, non-linear exploration allowed; story missions gate only the main questline)
1. **The Landing** — Establish Fort Sentinel, tutorial, first night survival, first horde defense. Teaches movement, shooting, ammo, base.
2. **The Dead City** — Greywood City: rescue civilians, find Dr. Kessler, restore the hospital generator, unlock the Medical Center upgrades.
3. **Broken Wings** — Restore Raven Airfield, repair the first helicopter, helicopter license, rooftop rescues.
4. **Iron Resistance** — Ironworks and military routes: recover armored vehicles, restore "Old Margaret", convoy escort, learn the truth about SIGNAL.
5. **Blackout** — AEGIS Facility: descend through 5 sublevels, face the Prototype, choose the ending.
6. **Dawn Protocol (post-game / seasonal)** — Endless operations, elite hordes, weekly raids, new region (Zone G: Lakeside Dam), new boss.

### Endings (player squad vote / leader's choice at the end of Chapter 5)
- **Cure** — upload Kessler's research; cure begins; Lena is saved at great cost.
- **Seal** — collapse the facility; contain the outbreak; Lena is lost; region quarantined permanently.
- **Burn** — destroy everything with a heavy strike; fast, ruthless, secret reputation penalty.
Each ending unlocks a unique title, emblem and cosmetic; Dawn Protocol content adapts to the most-chosen ending server-wide for flavor text.

### Narrative delivery (must implement)
- Radio briefings (text + voice-placeholder + subtitles), in-world audio logs (40+), documents/notes (60+), dog tags, graffiti, environmental storytelling props, NPC barks, in-engine cutscenes (camera paths with letterbox, skippable, once per player).
- A Codex menu: Characters, Locations, Infected Types, Documents, Audio Logs, Timeline.
- Collectibles: 40 audio logs, 60 documents, 25 dog tags, 12 hidden "ECHO Beacons" (unlock a rare cosmetic set).

### Echo's lost nights (chapters made in Blender, H1-H9)
1. **The Last Call** (Greywood police station). Every night at 3:17 the dead call the emergency line, and dispatcher
   **Ines Varga** answers, because the Choir leaves the living alone while somebody talks to it. **Anton Weiss**, the
   Warden, locked the cells to keep the town safe and himself in with them. Ines reveals the first call: two days before the
   outbreak, a man with the call sign Echo, in the player's own voice. Choice: take Ines along, or let her stay on the line.
2. **The Night Ward** (St. Halden Hospital, on the hill). The tenth call came from room 214 and asked for Echo by name.
   **Matron Edda Krall** volunteered to be fed by three pumps and lets nobody leave. The night porter **Tomas Wren** plays the
   organ so that the patients lie still. He remembers: three weeks ago six members of Echo signed the papers in room 214;
   AEGIS recorded their voices for four nights, and they do not remember it. The Choir needed a voice nobody would hang up
   on. Choice: take the reel (proof, but the Choir hunts you), or burn it.
3. **The Transmitter** (radio station on the mountain). Somebody sends the player's own voice to every radio, each night at 3:17.
   **Viktor Amsel**, the Cantor, wanted to build a voice everybody would follow, and now sings through the horns in the yard.
   In the studio sits **Jonas Reke**, Echo Six: six signed, five went home and forgot, one had to stay and teach the voice new
   words. Choice: tell the valley the truth (Jonas stays, the Choir hunts you), or pull the plug (Jonas comes along).
4. **The 3:17 Train** (announced). In the tunnels under Greywood a train starts that nobody drives.
