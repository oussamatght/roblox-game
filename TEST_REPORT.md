# TEST REPORT

2026-12-25, Windows laptop, Roblox Studio, branch `horror-transformation`. "Played" means in a running Studio session with real
key presses; where a test tool moved the character this is said.

## Automatic
| Check | Result |
|---|---|
| Unit tests at start of the game (all old ones kept) | 503 passed, 0 failed |
| `tools/static_check.py`, `tools/check_utf8.py`, stylua, selene | no errors (selene: 46 old warnings) |
| `rojo build default.project.json` | builds |
| Search for secrets before each push | nothing found |

New test files: Chapter80, Saves81, View82, Hospital83, Transmitter84, Dodge85.

## Played by one player
| What | Result |
|---|---|
| Chapter 1 from phone call to ending | works (walking between rooms replaced by a test command) |
| Chapter 2: register, wrong and right code, valve, boiler, stairs, tape, Matron, Tomas, choice, escape, ending, reward | works (same) |
| Both endings of chapter 2 | work |
| Chapter 2 starts by itself after chapter 1 | works |
| Chapter 3: papers, safe code typed on the keyboard, crank, engine, machine gun, three wheels, the Cantor (seven horns until he falls), Jonas | works (moved between rooms by a test command, player made unkillable for the test) |
| Both endings of chapter 3, with film, reward and return to the open world | work (the boss fight was skipped by command in these two runs) |
| Tape recorder saves; dying brings you back at the recorder after about 8 s | works |
| New Game, Continue, Load, second confirmation, delete, switching between saves | work, with Studio's temporary memory |
| Dodge: run + crouch moves 10 studs; crouch alone still crouches; with two infected attacking, health falls without it and not during it (time of the dodge held open by command) | works |
| Jonas breathes and turns; weapon bar and ammunition apart in a small window | works |
| Third person, four graphics presets | work |

## Can every place be reached on foot?
A script asked Roblox's pathfinding for the way from the start to every mark, with doors open.
- Hospital: 61 of 61 places.
- Transmitter: 71 of 71 places.
- Station: 61 of 62. The last one is the wall clock, which nobody has to reach.
- This found a fault: people could walk through the lobby's east door, the infected could not. The door was moved by half a
  stud in Blender, and a new test guards against it.

## Two real players (Studio server with two clients)
69 checks over all three chapters in one run, 0 failed. Among them: both see the same doors and papers, a wrong code is refused, the guest can
close a pump, both turn the wheels together, the guest silences a horn, only the host decides, the exit waits for the friend, each gets their own reward, only the host's save changes,
the host leaving does no harm.

## Not tested
- Real saving on Roblox servers and joining across servers (needs a published game).
- A real phone, a real gamepad (also: the dodge on them).
- The dodge used by two players at once (the 69 checks were repeated with it in the game, but nobody dodged).
- Four and six players (this PC has not enough memory for so many clients).
- Loudness and mood of music and sounds (a person has to listen).
- Frame rate on an ordinary phone or PC.
- A full run on foot by a person without test commands, and so the real difficulty.
