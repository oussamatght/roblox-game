<p align="center">
  <img src="docs/images/banner.webp" alt="Task Force Echo, Signal Lost. A soldier holds up a torch while glowing-eyed zombies close in behind him." width="100%">
</p>

Task Force Echo is a first-person co-op zombie survival game for Roblox. You land at Fort Sentinel, a military base inside a quarantined region, and push out world by world with a squad of up to four. Finish a world's missions, kill its boss, and the next world opens.

**Game link** <a href="https://www.roblox.com/fr/games/74079666426418/18-Worlds-Zombie-Siege">Start play here  </a>

**Status:** in development. All 18 worlds are built; see [what still needs work](#status).

[Features](#features) · [Worlds](#worlds) · [Getting started](#getting-started) · [Controls](#controls) · [How it is built](#how-it-is-built) · [Docs](#documentation)

## Story

In 2032, AEGIS Biotechnologies tested a therapy that was meant to repair dying cells. It linked them instead. The infected now answer to a faint shared signal, and the city of Greywood has been silent for six weeks. Task Force ECHO is the rescue unit sent in to find out why.

## Features

- **An 18-world campaign.** Each world has its own region, infected, main missions and final boss, from a ruined city to a floating storm island. At the AEGIS facility, the squad votes on how the outbreak ends.
- **Co-op that matters.** Squads of four, revives, pings, item trading and six classes: Assault, Medic, Engineer, Marksman, Pilot and Heavy. Each class has its own ability and skill tree.
- **52 fictional weapons.** Rifles, pistols, shotguns, snipers, SMGs, LMGs, melee and specials such as the Arc Coil, plus attachments that change how they handle.
- **15 vehicles.** Cars, a motorbike, armored vehicles, tanks, four helicopters and two planes, all with fuel, ammo and damage.
- **Infected that react.** They follow sound and light. Runners flank, Stalkers hunt at night and Mimics call for help in a survivor's voice.
- **A base worth defending.** Upgrade Fort Sentinel, trade at its shops and hold the gate during night assaults.
- **Three languages, three inputs.** English, French and Arabic (right to left), on keyboard and mouse, gamepad or touch.

## Worlds

| # | World | Level | Final boss |
|--:|---|--:|---|
| 1 | Greywood City | 1 | The Mutated Warlord |
| 2 | Ironworks | 9 | Iron Juggernaut |
| 3 | Blackpine Forest | 13 | The Stalker |
| 4 | Raven Airfield | 17 | The Screamer |
| 5 | Frostbite Mountains | 21 | The Frozen Beast |
| 6 | Deadwater Port | 24 | Leviathan |
| 7 | AEGIS Research Facility | 25 | The Prototype |
| 8 | Military Bunker | 33 | General Ironclad |
| 9 | Nuclear Wasteland | 36 | Meltdown |
| 10 | Underground Metro | 39 | Tunnel Maw |
| 11 | Desert Military Base | 42 | Quarry Colossus |
| 12 | Abandoned Village | 45 | The Hollow Reaper |
| 13 | Biohazard Laboratory | 48 | Patient Genesis |
| 14 | Sky Island | 51 | Storm Tyrant |
| 15 | Power Plant | 54 | The Dynamo |
| 16 | Prison Complex | 57 | Warden Zero |
| 17 | Sunken City | 60 | The Abyssal King |
| 18 | Shadow Research Zone | 63 | The Origin |

Levels are recommendations. World access depends only on finishing the world before it.

## Getting started

You need [Roblox Studio](https://create.roblox.com/) and [Rokit](https://github.com/rojo-rbx/rokit), which installs the project's tools at the right versions.

```sh
git clone https://github.com/oussamatght/roblox-game.git
cd roblox-game
rokit install
rojo plugin install
rojo serve
```

1. Open a place in Roblox Studio and press **Connect** in the Rojo plugin.
2. Press **Play** (F5), wait for the main menu, then choose **Deploy**.
3. Check the Output window for the `unit tests: … passed, 0 failed` line.

To build a place file instead of syncing live:

```sh
rojo build default.project.json -o ZombieApocalypse.rbxlx
```

Studio play sessions use a temporary profile. To test saving, publish the place and turn on Studio access to API services. The other one-time steps are in [MANUAL_STEPS](docs/MANUAL_STEPS.md).

### Test tools

In Studio, press **F8** for the test panel, or type commands in chat:

| Command | What it does |
|---|---|
| `/help` | Lists every command |
| `/goto <place>` | Teleports you |
| `/mission <id>`, `/skip` | Starts a mission, or completes its current step |
| `/allweapons`, `/vehicle <id>` | Gives you every gun, or spawns a vehicle |
| `/zombies [n]`, `/boss <id>` | Spawns enemies |
| `/god`, `/heal` | Keeps you alive |

The server checks each command, and outside Studio they work only for listed admins. [PLAYTEST](docs/PLAYTEST.md) walks through the whole game.

## Controls

| Action | Keyboard and mouse | Xbox controller |
|---|---|---|
| Move, look | WASD, mouse | Left stick, right stick |
| Sprint, crouch | Left Shift, Left Ctrl | LS click, B |
| Fire, aim | Left click, right click | RT, LT |
| Reload | R | X |
| Interact | E | Y |
| Class ability | Q | LB |
| Grenade | G | RB |
| Heal | H | D-pad down |
| Flashlight | F | D-pad left |
| Ping | Z | D-pad up |
| Inventory, map, missions | Tab, M, J | View, or through the pause menu |

On-foot keyboard keys can be changed in **Settings → Controls**, and AZERTY layouts are detected automatically. Vehicle, aircraft and touch controls are in [CONTROLS](docs/CONTROLS.md).

## How it is built

- **The server decides.** Clients send what they want to do. The server checks ownership, cooldowns, ammo, range, line of sight and price, and limits how often each remote can fire.
- **Numbers live in config.** Weapons, infected, vehicles, missions and prices are typed modules in `Shared/Config`, so balancing the game doesn't mean editing its logic.
- **Services and controllers.** Server services and client controllers share one lifecycle and start from a single bootstrap on each side.
- **Safe saves.** Player profiles are session-locked and versioned, with retries when a save fails.
- **Built for phones too.** World streaming, pooled effects and fewer AI updates for distant infected keep the cost down.

```text
src/
├── ReplicatedStorage/Shared/     Config, pure logic, networking, UI kit, localization
├── ServerScriptService/Server/   Bootstrap and game services
├── ServerStorage/                Model factory, world regions, art, unit tests
└── StarterPlayer/                Client controllers and screens
assets/audio/                     Original sounds and voice lines
docs/                             Design, architecture, roadmap and test guides
tools/                            Validation, audio generation, economy simulator
```

### Checks

The unit tests in `src/ServerStorage/Tests` run each time the server starts in Studio. On Windows, run the static checks with:

```powershell
powershell -ExecutionPolicy Bypass -File tools/validate.ps1
```

It checks file encoding, project rules, the Rojo build and linting.

## Status

All 18 worlds have their region, missions and boss in place, but the campaign hasn't been tested from start to finish yet. The main gaps:

- Several later regions, boss arenas and weapon models still need a visual check in Studio.
- Most worlds have main missions only. Optional side missions are in Greywood City and Raven Airfield.
- Touch controls need testing on real phones.

Next up: attachments with visible stat changes, a rework of vehicle ammo and fuel, and a full pass on phone and controller input. [ROADMAP_EXPANSION](docs/ROADMAP_EXPANSION.md) has the plan and [KNOWN_ISSUES](docs/KNOWN_ISSUES.md) has the details.

## Documentation

| Topic | Read |
|---|---|
| Game | [Design](docs/GAME_DESIGN.md), [story](docs/STORY.md) (spoilers), [world design](docs/WORLD_DESIGN.md), [economy](docs/ECONOMY.md) |
| Content | [Weapons](docs/WEAPONS.md), [infected](docs/ZOMBIES.md), [vehicles](docs/VEHICLES.md), [audio](docs/AUDIO.md), [interface](docs/UI_UX.md) |
| Code | [Architecture](docs/ARCHITECTURE.md), [decisions](docs/DECISIONS.md), [testing](docs/TESTING.md), [assets](docs/ASSET_MANIFEST.md) |
| Progress | [Progress](docs/PROGRESS.md), [changelog](docs/CHANGELOG.md), [expansion roadmap](docs/ROADMAP_EXPANSION.md) |

`CLAUDE.md` holds the rules for AI coding agents working in this repository.

---

Made by [oussamatght](https://github.com/oussamatght). The weapons, vehicles and organizations in it are fictional.
