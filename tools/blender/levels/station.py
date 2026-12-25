"""Greywood police station (chapter 1). Studs, Z up, +Y = north. Rooms are inner rectangles; walls are 1 thick between them.
Everything a designer would change is in this file; build_level.py turns it into meshes, colliders, lights and markers."""
from meshlib import col

NAME = "Station"
B = -16  # floor of the basement
TILE, PANEL, BRICK, BLOCK = "tile", "panel", "brick", "block"

# name: (x0, y0, x1, y1, floor z, height, style)
ROOMS = {
    "Lobby": (-24, -40, 24, 16, 0, 22, "lobby"),
    "Bullpen": (-77, -40, -25, 0, 0, 13, "office"),
    "Captain": (-77, 1, -53, 25, 0, 13, "wood"),
    "Evidence": (-52, 1, -25, 25, 0, 13, "store"),
    "CorrE": (25, -8, 85, 3, 0, 13, "hall"),
    "Safe": (25, -40, 52, -9, 0, 13, "break"),
    "Locker": (53, -40, 85, -9, 0, 13, "locker"),
    "Armory": (25, 4, 52, 28, 0, 13, "store"),
    "Stair": (53, 4, 85, 28, 0, 13, "hall"),
    "Dispatch": (-24, 17, 24, 45, 0, 13, "dispatch"),
    "StairB": (53, 4, 85, 28, B, 12, "base"),
    "CorrB": (13, 9, 52, 19, B, 12, "base"),
    "Gen": (13, -32, 52, 8, B, 12, "machine"),
    "Cells": (-40, -32, 12, 19, B, 12, "cells"),
    "Sally": (-77, -10, -41, 19, B, 12, "machine"),
}
HOLES = {("Stair", "floor"): (56, 18, 82.4, 27.2), ("StairB", "ceil"): (56, 18, 82.4, 27.2)}

RAMPS = [(56.2, 82.3, 18.2, 27.2, B, 0)]  # x0, x1, y0, y1, low, high
SOLIDS = [(56, 17.6, -4, 82.4, 18, 3.4)]  # the railing upstairs
EXTRA = ["item_paper", "item_fuse2", "item_armorykey", "item_shotgun", "item_med", "item_ammo", "riot_shield", "riot_helmet"]

# id, wall axis, wall coordinate, centre along the wall (whole numbers: narrow doors between them are closed to pathfinding), floor z, width, height, leaf, what it needs
DOORS = [
    ("LobbyMain", "y", -40.5, 0, 0, 9, 9, "gate_steel", "sealed"),
    ("LobbyBullpen", "x", -24.5, -20, 0, 9.2, 8.4, "door_wood", None),
    ("LobbyEast", "x", 24.5, -3, 0, 4.6, 8.4, "door_wood", None),
    ("Captain", "y", .5, -65, 0, 4.6, 8.4, "door_wood", None),
    ("Evidence", "y", .5, -38, 0, 9, 9, "gate_steel", "power"),
    ("Safe", "y", -8.5, 38, 0, 4.6, 8.4, "door_metal", None),
    ("Locker", "y", -8.5, 69, 0, 4.6, 8.4, "door_metal", None),
    ("Armory", "y", 3.5, 38, 0, 4.6, 8.4, "door_metal", "armorykey"),
    ("Stair", "y", 3.5, 69, 0, 4.6, 8.4, "door_metal", None),
    ("Dispatch", "y", 16.5, 0, 0, 9.2, 8.4, "door_metal", "keycard"),
    ("StairB", "x", 52.5, 14, B, 4.6, 8.4, "door_metal", None),
    ("Gen", "y", 8.5, 40, B, 4.6, 8.4, "door_metal", None),
    ("CorrCells", "x", 12.5, 14, B, 4.6, 8.4, "door_metal", "sealed"),
    ("GenCells", "x", 12.5, -16, B, 9, 9, "gate_steel", "power"),
    ("Sally", "x", -40.5, 4, B, 9, 9, "gate_steel", "warden"),
    ("Exit", "x", -77.5, 4, B, 9, 9, "gate_steel", "end"),
]
WINDOWS = [("y", -40.5, x, 3, 5, 8) for x in (-17, -10.5, 10.5, 17)] + [("y", -40.5, x, 3, 5, 8) for x in (-70, -58, -46, -34, 32, 45, 60, 77)] \
    + [("x", -77.5, y, 3, 5, 8) for y in (-30, -12, 12)] + [("y", 45.5, x, 3, 5, 8) for x in (-16, 16)]

STYLES = {  # floor (material, colour, checker colour), lower wall, upper wall, ceiling, trim
    "lobby": (("Marble", col(150, 146, 130), col(70, 78, 70)), ("wood", col(86, 54, 36)), ("Plaster", col(158, 150, 122)), ("Plaster", col(150, 144, 124)), col(80, 50, 34)),
    "office": (("WoodPlanks", col(112, 82, 56), None), ("wood", col(98, 64, 42)), ("Plaster", col(142, 146, 120)), ("Plaster", col(150, 146, 128)), col(78, 50, 34)),
    "wood": (("WoodPlanks", col(96, 66, 44), None), ("wood", col(84, 50, 34)), ("Plaster", col(96, 104, 84)), ("Plaster", col(148, 142, 122)), col(70, 42, 28)),
    "hall": (("CeramicTiles", col(150, 146, 128), col(104, 116, 104)), ("tile", col(92, 122, 104)), ("Plaster", col(160, 154, 130)), ("Plaster", col(150, 146, 128)), col(60, 80, 70)),
    "break": (("CeramicTiles", col(158, 146, 118), col(120, 92, 70)), ("tile", col(150, 132, 96)), ("Plaster", col(176, 154, 112)), ("Plaster", col(162, 152, 126)), col(92, 60, 40)),
    "locker": (("CeramicTiles", col(140, 148, 142), None), ("tile", col(104, 128, 122)), ("Plaster", col(146, 150, 136)), ("Plaster", col(144, 144, 130)), col(56, 74, 70)),
    "store": (("Concrete", col(116, 112, 102), None), ("paint", col(84, 96, 86)), ("Brick", col(134, 124, 106)), ("Concrete", col(112, 110, 102)), col(58, 62, 58)),
    "dispatch": (("CeramicTiles", col(92, 96, 90), col(74, 78, 74)), ("wood", col(82, 62, 46)), ("Plaster", col(116, 122, 108)), ("Plaster", col(112, 112, 102)), col(54, 46, 38)),
    "base": (("Concrete", col(104, 100, 92), None), ("paint", col(70, 84, 76)), ("Brick", col(120, 110, 96)), ("Concrete", col(98, 96, 90)), col(50, 54, 52)),
    "machine": (("DiamondPlate", col(84, 86, 84), None), ("paint", col(112, 92, 44)), ("Concrete", col(116, 112, 102)), ("Concrete", col(92, 90, 84)), col(50, 52, 50)),
    "cells": (("Concrete", col(100, 98, 90), None), ("paint", col(82, 96, 98)), ("Brick", col(128, 122, 110)), ("Concrete", col(96, 94, 88)), col(48, 52, 54)),
}

PROPS = []  # (kit piece, x, y, z, turn, solid)
SOLID = set("""desk desk_broken cabinet cabinet_open locker locker_open bench pew filing_shelf safe radiator generator table sofa counter
vending recorder trunk console server column railing patrol_car street_lamp fence crate barrel gun_rack bunk toilet bars plant_dead bin""".split())


def put(kind, x, y, z=0, turn=0, solid=None):
    PROPS.append((kind, x, y, z, turn, kind in SOLID if solid is None else solid))


def office_desk(x, y, turn, chair=True, screen=True, broken=False):
    import math
    a = math.radians(turn)
    def at(dx, dy):
        return x + dx * math.cos(a) - dy * math.sin(a), y + dx * math.sin(a) + dy * math.cos(a)
    put("desk_broken" if broken else "desk", x, y, 0, turn)
    if broken:
        return
    if screen:
        put("crt", *at(.9, .3), 2.82, turn + 180 - 14)
    put("phone", *at(-1.7, .2), 2.82, turn + 190)
    if chair:
        put("office_chair", *at(.4, 2.6), 0, turn + 20 + (x * 7 + y * 13) % 70 - 35)


# lobby ------------------------------------------------------------------------------------------------------------------
put("reception", 0, 2)
put("crt", -4.2, -.9, 2.64, 0)
put("phone", 2.6, -1.2, 2.64, 0)
put("office_chair", .5, 1.6, 0, 160)
for x in (-14, 14):
    for y in (-28, -8):
        put("column", x, y)
for x, y, t in ((-20.5, -29, 90), (-20.5, -10, 90), (20.5, -29, -90), (20.5, -15, -90)):
    put("pew", x, y, 0, t)
put("wall_clock", 0, 15.9, 12.5, 0)
put("corkboard", -12, 16, 0, 0)
put("plant_dead", -21.5, 13)
put("plant_dead", 21.5, 13)
put("debris", 9, -20, .02, 30)
put("debris", -6, -31, .02, 100)
put("papers", -3, -12, .02)
put("papers", 6, -7, .02, 60)
put("cables", 8, -18, 22, 0)
put("filing_shelf", 17.5, 14.8, 0, 0)
for x, y in ((-14, -18), (14, -18), (0, -30), (0, -6)):
    put("lamp_tube", x, y, 22, 90)
for y in (-34, -14, 8):
    put("lamp_wall", -24, y, 7.5, 90)
for y in (-34, -14, 10):
    put("lamp_wall", 24, y, 7.5, -90)
put("bin", 12, 9)
# bullpen
for x, y, t, k in ((-34, -31, 0, 0), (-34, -10, 180, 0), (-46, -31, 0, 1), (-46, -10, 180, 0), (-58, -31, 0, 0), (-58, -10, 180, 2), (-69, -20, 90, 0)):
    office_desk(x, y, t, broken=k == 1, screen=k != 2)
for i in range(5):
    put("cabinet_open" if i == 2 else "cabinet", -48.5 - i * 1.7, -1.1, 0, 0)
put("whiteboard", -76.95, -24, 0, 90)
put("corkboard", -25, -33, 0, -90)
put("radiator", -52, -39.6, 0, 180)
put("radiator", -64, -39.6, 0, 180)
for x in (-34, -52, -70):
    put("lamp_tube" if x != -52 else "lamp_tube_dead", x, -20, 13, 0)
put("tiles_fallen", -52, -21, .02)
put("cables", -51, -19, 13)
put("papers", -40, -19, .02)
put("papers", -63, -14, .02, 80)
put("debris", -73, -36, .02)
put("bin", -50, -28)
put("bin", -38, -13)
put("plant_dead", -74.5, -3)
# captain
put("desk", -65, 14, 0, 0)
put("crt", -63.6, 14.2, 2.82, 172)
put("phone", -66.8, 14, 2.82, 180)
put("office_chair", -65, 17.6, 0, 8)
put("chair_wood", -67.5, 9.5, 0, 190)
put("chair_wood", -62, 9.8, 0, 165)
put("safe", -55, 23, 0, 0)
put("filing_shelf", -74.8, 23.9, 0, 0)
put("filing_shelf", -69.7, 23.9, 0, 0)
put("corkboard", -53, 11, 0, -90)
put("wall_clock", -61.5, 24.9, 8.4, 0)
put("lamp_tube", -65, 12, 13, 0)
put("plant_dead", -55, 3.5)
put("papers", -66, 11, .02)
# evidence
for x in (-49, -43.8, -33.6, -28.4):
    put("filing_shelf", x, 23.9)
for x in (-49, -43.8):
    put("filing_shelf", x, 13, 0, 0)
put("table", -31, 12, 0, 90)
put("crate", -27, 4, 0, 12)
put("crate", -27.2, 7.4, 0, -8)
put("crate", -27.1, 5.4, 2.8, 30)
put("lamp_tube", -38, 13, 13, 0)
put("gun_rack", -52, 6, 0, 90)
# east corridor
for x in (33, 53, 76):
    put("lamp_tube" if x != 53 else "lamp_tube_dead", x, -2.5, 13, 0)
put("bench", 48, 2.1, 0, 0)
put("bench", 58, -7.2, 0, 180)
put("vending", 83.3, -2.5, 0, -90)
put("radiator", 46, -8.1, 0, 180)
put("pipes", 30, -7, 13)
put("pipes", 40, -7, 13)
put("debris", 62, 1, .02)
put("papers", 44, -3, .02)
put("cables", 53, -1, 13)
put("lamp_red", 38, 3.2, 9.6, 0)
put("lamp_red", 69, 3.2, 9.6, 0)
# safe room
put("recorder", 30, -10.4, 0, 0)
put("trunk", 49.5, -22, 0, -90)
put("sofa", 27, -26, 0, 90)
put("table", 39, -26, 0, 0)
for x, y, t in ((37.5, -23.5, 10), (41, -28.7, 190)):
    put("chair_wood", x, y, 0, t)
put("counter", 46, -38.8, 0, 180)
put("filing_shelf", 34, -38.9, 0, 180)
put("lamp_tube", 38.5, -25, 13, 0)
put("lamp_wall", 25, -33, 7, 90)
put("lamp_wall", 52, -30, 7, -90)
put("wall_clock", 25.1, -18, 9, 90)
put("plant_dead", 50, -11.2)
put("corkboard", 45, -9, 0, 0)
# locker room
for i in range(8):
    put("locker_open" if i in (2, 6) else "locker", 84.1, -37.5 + i * 1.75, 0, -90)
for i in range(7):
    put("locker_open" if i == 4 else "locker", 53.9, -37.5 + i * 1.75, 0, 90)
for i in range(5):
    put("locker", 66 + i * 1.75, -22, 0, 0)
    put("locker_open" if i == 1 else "locker", 66 + i * 1.75, -23.9, 0, 180)
put("bench", 69.5, -31, 0, 0)
put("bench", 62, -16, 0, 90)
put("lamp_tube", 62, -28, 13, 90)
put("lamp_tube_dead", 77, -18, 13, 90)
put("tiles_fallen", 77, -18, .02)
put("pipes", 60, -39, 13)
put("pipes", 74, -39, 13)
put("papers", 70, -35, .02)
# armory
put("gun_rack", 25, 14, 0, 90)
put("gun_rack", 25, 21, 0, 90)
put("gun_rack", 39, 28, 0, 0)
put("table", 40, 16)
put("crate", 49.5, 25.5, 0, 6)
put("crate", 49.8, 22.3, 0, -10)
put("filing_shelf", 51, 13, 0, -90)
put("lamp_tube", 39, 16, 13, 0)
# stairs
put("stairs", 82.2, 22.6, 0, 0, False)
for x in (58.5, 63.5, 68.5, 73.5, 78.5):
    put("railing", x, 17.8, 0, 0)
put("lamp_tube", 69, 10, 13, 0)
put("lamp_red", 53, 14, 9, 90)
put("cabinet", 54.2, 26.5, 0, 90)
# dispatch
for x in (-14, -7, 7, 14):
    put("console", x, 34, 0, 90)
    put("office_chair", x, 30.4, 0, 180 + x * 3)
for i, x in enumerate((-22.4, -19.9, 19.9, 22.4)):
    put("server", x, 43.4)
put("console", 0, 41, 0, 90)
put("whiteboard", -24, 26, 0, 90)
put("corkboard", 24, 26, 0, -90)
for x in (-12, 12):
    put("lamp_tube", x, 30, 13, 0)
put("sofa", -20, 19, 0, 180)
put("crate", 6.4, 19.5, 0, 14)
put("desk_broken", -7, 21, 0, 30)
put("papers", 0, 26, .02)
# basement -----------------------------------------------------------------------------------------------------------------
for x in (58, 66):
    put("barrel", x, 5.6, B, x)
put("crate", 82.5, 7, B, 8)
put("lamp_red", 53, 9, B + 8.5, 90)
put("lamp_tube", 69, 10, B + 12, 0)
for x in (18, 28, 38, 48):
    put("pipes", x, 17.2, B + 12)
for x in (22, 43):
    put("lamp_tube" if x == 43 else "lamp_tube_dead", x, 13, B + 12, 0)
put("debris", 24, 15, B + .02)
put("barrel", 50.3, 17.4, B)
put("lamp_red", 40, 8.95, B + 9.3, 180)
put("generator", 34, -21, B, 0)
put("fusebox", 51.95, -8, B, -90)
put("breaker", 22, 7.95, B, 0)
put("breaker", 26, 7.95, B, 0)
for x, y in ((16, -29), (18.6, -29.5), (16.4, -26.4), (49, -29.5)):
    put("barrel", x, y, B, x * 40)
for y in (-26, -14, -2):
    put("duct", 45, y, B + 12, 0)
for x in (20, 30):
    put("pipes", x, 5.5, B + 12)
put("lamp_tube", 32, -4, B + 12, 0)
put("lamp_tube", 32, -28, B + 12, 0)
put("lamp_red", 13, -9.5, B + 9.4, 90)
put("cables", 28, -10, B + 12)
put("crate", 49, -1, B, 10)
put("crate", 48.6, 3, B, -6)
# cells: five along the south wall, bars at y = -18
for i in range(5):
    x = -35 + i * 10.4
    put("bunk", x - 1.4, -30.3, B, 0)
    put("toilet", x + 3.2, -31, B, 0)
    put("bars", x - 2.6, -18, B, 0)
    if i != 2:
        put("door_cell", x + 2.6, -17.6, B, 0, True)
    else:
        put("door_cell", x - 1.8, -17.2, B, 0, False)
for x in (-34, -14, 2):
    put("breaker", x, 18.95, B, 0)
for x in (-30, -14, 2):
    put("lamp_tube", x, -6, B + 12, 0)
put("lamp_red", -40, 12, B + 9.4, 90)
put("lamp_red", 12, -9.5, B + 9.4, -90)
put("table", -27, 4, B, 20)
put("chair_wood", -23, 6.5, B, 70)
put("debris", -8, 8, B + .02)
put("debris", -33, -9, B + .02, 50)
put("pipes", -28, 17.6, B + 12)
put("pipes", -8, 17.6, B + 12)
# sally port
put("patrol_car", -58, 12.5, B, 100)
for x, y in ((-44, 16.5), (-46.6, 17), (-44.4, -7.5)):
    put("barrel", x, y, B, x * 33)
put("crate", -74, -7, B, 7)
put("crate", -70.6, -7.4, B, -12)
put("lamp_tube", -59, 0, B + 12, 90)
put("lamp_red", -77, 11, B + 9.4, 90)
put("duct", -60, -6, B + 12)
# street ------------------------------------------------------------------------------------------------------------------
put("patrol_car", 14, -62, 0, 28)
put("patrol_car", -40, -76, 0, -70)
for x in (-60, -20, 20, 60):
    put("street_lamp", x, -58, 0, 0)
for i in range(18):
    x = -85 + i * 10
    if abs(x) > 8:
        put("fence", x, -52, 0, 0)
for x in (-9, 9):
    put("plant_dead", x, -45)
put("debris", 4, -56, .02)
put("barrel", 26, -60, 0, 0)

# what happened here
for k, x, y, z, t in (("drag", -20, -20, 0, 0), ("stain", -26, -18, 0, 30), ("stain", 60, -4, 0, 80), ("drag", 66, -3.4, 0, 6), ("stain", 74, -31, 0, 200),
                      ("drag", -14, -12, B, 90), ("stain", -14, -22, B, 10), ("stain", -30, 0, B, 140), ("drag", 30, 14, B, 0), ("stain", 24, -8, B, 60),
                      ("stain", 3, -11, 0, 300), ("drag", 3, 12, 0, 90), ("stain", -60, -22, 0, 45)):
    put(k, x, y, z + .01, t)
put("tape", 0, 15.9, 0, 0)

# lights: kind, x, y, z, colour, range, brightness, group (night = always, grid = with power, red = after the alarm), flicker
LIGHTS = []
WARM, COLD, MOON, REDL = (255, 206, 150), (206, 228, 214), (120, 150, 200), (255, 50, 36)


def light(kind, x, y, z, c, r, b, group, flicker=0):
    LIGHTS.append((kind, x, y, z, c, r, b, group, flicker))


for x, y in ((-14, -18), (14, -18), (0, -30), (0, -6)):
    light("point", x, y, 17, COLD, 38, .75, "grid")
for y in (-34, 8):
    light("point", -21.6, y, 8.9, WARM, 24, .75, "night", 1 if y == 8 else 0)
light("point", 21.6, -14, 8.9, WARM, 24, .75, "night", 2)
light("point", 0, -5, 7, WARM, 22, .8, "night")
for x in (-34, -70):
    light("point", x, -20, 10.5, COLD, 26, .9, "grid", 1 if x == -70 else 0)
light("point", -65, 12, 10.5, WARM, 24, .9, "night")
light("point", -38, 13, 10.5, COLD, 26, .8, "grid")
for x in (33, 76):
    light("point", x, -2.5, 10.5, COLD, 26, .8, "grid", 1 if x == 76 else 0)
light("point", 58, -2.5, 9, WARM, 24, 1.1, "night", 1)
light("point", 82, -2.5, 6, (240, 200, 160), 14, .8, "night", 2)
light("point", 38.5, -25, 10.5, WARM, 34, 1.2, "night")
light("point", 27, -33, 8.4, WARM, 16, .7, "night")
light("point", 62, -28, 10.5, COLD, 26, .7, "grid", 1)
light("point", 39, 16, 10.5, COLD, 26, .8, "grid")
light("point", 69, 10, 10.5, COLD, 26, .7, "night", 1)
for x in (-12, 12):
    light("point", x, 30, 9.5, (160, 210, 220), 30, 1, "night")
light("point", 69, 10, B + 9.5, COLD, 24, .7, "night", 2)
light("point", 43, 13, B + 9.5, COLD, 24, .7, "grid")
light("point", 32, -4, B + 9.5, WARM, 26, .8, "night", 1)
light("point", 32, -28, B + 9.5, COLD, 26, .8, "grid")
for x in (-30, -14, 2):
    light("point", x, -6, B + 9.5, COLD, 28, .9, "grid", 1 if x == -14 else 0)
light("point", -59, 0, B + 9.5, COLD, 34, 1.2, "grid")
light("point", -59, 14, B + 8, WARM, 26, 1.2, "night", 1)
for p in PROPS:
    if p[0] == "lamp_red":
        import math
        a = math.radians(p[4])
        light("point", p[1] + math.sin(a) * 1.4, p[2] - math.cos(a) * 1.4, p[3] + .3, REDL, 22, 1.4, "red", 3)
for ax, c, at, sill, w, h in WINDOWS:
    if ax == "y" and c < 0 and abs(at) in (17, 58, 34, 45, 60) or ax == "x" and at == 12:
        light("moon", at if ax == "y" else c - 3, c - 3 if ax == "y" else at, sill + 9, MOON, 34, 2.2, "night")
for x in (-60, -20, 20, 60):
    light("point", x, -61, 15.2, (255, 196, 124), 50, 3, "night", 1 if x == 20 else 0)
light("spot", 14, -70, 3, (230, 230, 210), 40, 2, "night", 2)
light("point", 0, -46.4, 10.5, (255, 190, 118), 30, 3.2, "night", 0)  # over the entrance
light("point", 14, -58, 8, (70, 110, 255), 34, 3.4, "night", 2)  # what is left of the patrol car's blue light

# markers: name, x, y, z, facing (degrees, 0 = north)
MARKS = [
    ("Street", 0, -70, 0, 0), ("Start", 0, -34, 0, 0), ("SafeSpawn", 39, -17, 0, 180), ("Save", 30, -11.6, 0, 0), ("Trunk", 48, -22, 0, 0),
    ("Doc_desk", -3, -1.2, 3.7, 0), ("Doc_calls", -34, -31, 2.9, 0), ("Doc_duty", -63, 12.9, 2.9, 0), ("Doc_warden", 58, -16, 1.7, 0),
    ("Doc_generator", 47, 13, B + .1, 0), ("Doc_break", 39, -26, 2.8, 0), ("Doc_cell", -14, -28, B + 2.2, 0), ("Doc_ines", 0, 33, 2.9, 0),
    ("Clock", 0, 15, 12.5, 0), ("Phone", 2.6, -1.2, 3.0, 0), ("SafeBox", -55, 21.6, 1.8, 0),
    ("Fuse_locker", 84, -34, 3, 0), ("ArmoryKey", -31, 12, 2.8, 0), ("Shotgun", 39, 27, 3, 0), ("FuseBox", 50.8, -8, B + 4, 0),
    ("GenSwitch", 38.8, -23, B + 3.8, 0), ("Panel1", -34, 18, B + 4, 0), ("Panel2", -14, 18, B + 4, 0), ("Panel3", 2, 18, B + 4, 0),
    ("Warden", -9.4, -25, B, 0), ("Arena", -14, 0, B, 0), ("Ines", 0, 37.5, 0, 180), ("ExitZone", -72, 4, B, 0),
    ("H_bull1", -40, -20, 0, 0), ("H_bull2", -56, -24, 0, 0), ("H_bull3", -68, -30, 0, 0), ("H_corr1", 72, -3, 0, 0), ("H_lock1", 74, -14, 0, 0),
    ("H_lock2", 58, -33, 0, 0), ("H_stairb", 74, 9, B, 0), ("H_corrb", 24, 12, B, 0), ("H_gen1", 20, -10, B, 0), ("H_gen2", 45, -26, B, 0),
    ("H_cell1", -35, -26, B, 0), ("H_cell2", 6, -26, B, 0), ("H_cell3", -24, -26, B, 0), ("H_lobby1", -16, -34, 0, 0), ("H_lobby2", 18, -34, 0, 0),
    ("H_lobby3", 0, -36, 0, 0), ("H_evi1", -46, 18, 0, 0), ("H_arm1", 46, 10, 0, 0), ("H_sally1", -66, 10, B, 0), ("H_sally2", -50, -5, B, 0),
    ("L_bull1", -46, -10, 2.9, 0), ("L_bull2", -69, -20, 2.9, 0), ("L_cap", -73, 22, 2.3, 0), ("L_evi1", -43.8, 13, 2.2, 0), ("L_evi2", -28.4, 23.8, 3.9, 0),
    ("L_safe1", 44, -38.6, 3.3, 0), ("L_safe2", 40.3, -26, 2.8, 0), ("L_lock", 53.9, -30.6, 3, 0), ("L_arm1", 40, 16, 2.8, 0), ("L_arm2", 49.8, 22.3, 2.9, 0),
    ("L_gen", 49, -1, B + 2.9, 0), ("L_cells", -27, 4, B + 2.8, 0), ("L_corr", 48, 2, 1.7, 0), ("L_corrb", 28, 11, B + .1, 0), ("L_disp", -7, 33, 2.9, 0),
]
