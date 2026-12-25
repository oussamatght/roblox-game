# CONTROLS

Source of truth: `src/ReplicatedStorage/Shared/Config/Controls.luau` (on foot). Vehicle keys apply only while seated.
Keyboard keys are rebindable in **Settings → Controls** (a taken key swaps with the other action; "Reset to defaults").
**Keyboard layout:** Roblox reads keys by their QWERTY *position*, so on an AZERTY keyboard Z Q S D already walk and
A is the ability key. AZERTY is detected automatically on first play (Settings → Controls → **QWERTY / AZERTY** to
change it); the only key it moves is the map, so the key printed **M** opens it. Every key on screen is shown with the
player's own key labels. The four walk keys can still be rebound one by one; the arrow keys always walk too.
The Xbox layout is fixed and conflict-free (checked by `Tests/Controls.spec`). Roblox reserves **Esc** for its own menu:
Esc closes our screens; **P / Menu** opens the pause menu.

## On foot
| Action | Keyboard / mouse | Xbox controller | Touch |
|---|---|---|---|
| Move / look | WASD (ZQSD on AZERTY) or arrows / mouse | Left stick / right stick | left thumb / drag |
| Jump | Space | A | jump button |
| Sprint (hold or toggle) | Left Shift | LS click | RUN |
| Crouch (hold or toggle) | Left Ctrl | B | ▼ |
| Fire / aim | LMB / RMB | RT / LT | FIRE / AIM |
| Reload | R | X | R |
| Grenade | G | RB | G |
| Class ability | Q | LB | Q |
| Interact / open / collect | E | Y | tap the prompt |
| Flashlight | F | D-pad ← | ☀ |
| Heal (medkit) | H or 5 | D-pad ↓ | + |
| Weapons 1-3 | 1 / 2 / 3, mouse wheel | D-pad → (cycle) | 1 2 3 |
| Throwable | 4 | (RB) | (G) |
| Inspect weapon | T | — | — |
| Ping / quick chat | Z or MMB / F1-F6 | D-pad ↑ / RS click (cycles, auto-sends) | ◎ |
| Inventory / map / missions | Tab / M / J | View / Menu → Map / — | ▤ / tap the minimap / — |
| Operator (character) screen | O | via pause menu | via pause menu |
| Character & equipment / codex | C / K | via pause menu | via pause menu |
| Pause menu | P | Menu | Ⅱ |

Settings → Gameplay: mouse and controller sensitivity, invert vertical look, field of view (65-95), sprint and crouch
hold/toggle.

## Class abilities (Q / LB)
Assault **Rush** (speed boost), Medic **Triage** (heals nearby players), Engineer **Field repair** (nearest vehicle),
Marksman **Mark targets** (highlights infected for everyone), Pilot **Refuel** (nearest vehicle), Heavy **Resupply**
(reserve ammo for nearby players). Cooldowns in `Config/Skills.luau → abilities`; shown bottom-centre.

## Vehicles
| Action | Keyboard/Mouse | Gamepad |
|---|---|---|
| Throttle/steer | W S A D | RT LT / left stick |
| Heli climb / descend | Space / Ctrl | R1 / L1 |
| Heli autoland / role action | G / E | - / X |
| Tank, driving alone: cannon / hull MG | Left click / Right click (aim with the mouse) | RT / LT |
| Helicopter / jet pilot: gun / rockets | Left click / Right click | RT / LT |

## Aircraft (planes)
| Action | Keyboard | Gamepad |
|---|---|---|
| Throttle up / down | Space / Ctrl | R1 / L1 |
| Pitch (S = nose up) / bank | S,W / A,D | Left stick |
| Landing gear | G | R3 |
Takeoff: full throttle, hold until airspeed passes `rotate`, pull back. Below `stall` the wing stops lifting. Flight assist (Settings) levels the wings on beginner/normal.

## Map (E14)
- Round **minimap** in the top-left corner (Settings → Graphics → "Show minimap" to hide it). North is up; the red ▲ is you and points where you look; Y = Vehicle Testing Yard, G = garage, H = helipad, $ = shop, ◆ = mission objective.
- **Full map**: M (keyboard), tap the minimap (touch), Menu → Map (controller). Zoom with the mouse wheel, pinch or + / −; drag to move; "Centre" jumps back to you. The legend explains every icon.

## Vehicles (E14 notes)
- Drive: WASD or the left stick (forward / reverse / steer); Left Shift = handbrake (wheeled). Get out: F / Y.
- Tanks: the driver steers the hull (pivot turns in place); the gunner seat aims the turret with the mouse / right stick and fires with LMB / RT.
- Change seat (driver ↔ gunner ↔ passenger): C / D-pad ↓. Horn: H / LS click. Lights: L. Tank shell type: R. Seat action (repair, winch, ...): E / X.
- Helicopters: WASD / left stick to fly forward and turn, Space / RB climb, Left Ctrl / LB descend, G / RS click landing assist.
- Free car, tank, helicopter and plane: **Vehicle Testing Yard**, Fort Sentinel west side next to the Armory (Y on the map). Car and tank: prompt on their pad. Helicopter (Kestrel) and plane (Sparrow): the two kiosks on the west side of the yard; the helicopter appears on the Fort helipad and the plane on the Raven Airfield runway, with you in the pilot seat. Return pad hands a yard vehicle back.
- Plane: Space / RB throttle up, Left Ctrl / LB throttle down, S / stick back to pull up (lift-off at about 70), A-D / stick to bank, G gear.

## Test tools (E15, Studio / admins only)
- **F8** or the **TEST (F8)** button under the minimap: Test panel (vehicles, weapons, player, world, missions, help).
- Chat commands: `/test`, `/help`, `/car`, `/tank`, `/heli`, `/plane`, `/vehicle <id>`, `/weapon <id>`, `/allweapons`, `/money [n]`, `/xp [n]`, `/heal`, `/god`, `/goto <zone|place>`, `/mission <id>`, `/skip`, `/day`, `/night`, `/zombies [n]`, `/clear`, `/boss <id>`, `/hurt [n]`. Full list with examples: docs/PLAYTEST.md.

## Mission guide (E15)
- Beam of light at the objective; line under the compass: world, place, distance, direction; edge arrow with distance when the objective is off screen.

## Map (M)
| Action | Mouse | Controller |
|---|---|---|
| Zoom | wheel (zooms toward the cursor), + / − buttons | + / − buttons |
| Pan | drag | — |
| Whole world / back to me | "Whole map" / "Me" buttons | same |
| World info | click a coloured world (without dragging) | select |

## Dodge (everywhere)
- **Crouch while running** (Ctrl + Shift, gamepad: B while the left stick is pressed), **L**, or DODGE on a phone.

## Story chapters
- **U**: first / third person (also in Settings). **E** (hold) uses, reads, opens. The menu holds saves and friends.
