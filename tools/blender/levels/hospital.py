"""St. Halden Hospital (chapter 2). Studs, Z up, +Y = north. Rooms are inner rectangles; walls are 1 thick between them.
Everything a designer would change is in this file; build_level.py turns it into meshes, colliders, lights and markers.
Ground floor: lobby, one long corridor, pharmacy, nurses' room (safe), X-ray, morgue, stairs, theatre, boiler, garage.
Upper floor: stairs, isolation room 214, corridor, the night ward (the Matron), chapel."""
import math
from meshlib import col, Mesh
import kit_hospital, kit_matron  # noqa: F401 (they put their pieces into the kit)

NAME = "Hospital"
U = 16  # the upper floor

# name: (x0, y0, x1, y1, floor z, height, style)
ROOMS = {
    "Lobby": (-20, -44, 20, -10, 0, 20, "lobby"),
    "Corr": (-72, -9, 72, 1, 0, 12, "hall"),
    "Pharm": (-72, -44, -46, -10, 0, 12, "pharm"),
    "Safe": (-45, -44, -21, -10, 0, 12, "break"),
    "XRay": (21, -44, 45, -10, 0, 12, "xray"),
    "Morgue": (46, -44, 72, -10, 0, 12, "morgue"),
    "Stair": (-72, 2, -40, 26, 0, 12, "hall"),
    "Theatre": (-39, 2, -8, 34, 0, 12, "theatre"),
    "Boiler": (-7, 2, 26, 34, 0, 12, "machine"),
    "Garage": (27, 2, 72, 34, 0, 12, "base"),
    "StairU": (-72, 2, -40, 26, U, 12, "hall"),
    "Iso": (-72, -20, -40, 1, U, 12, "cells"),
    "CorrU": (-39, 2, -26, 34, U, 12, "hall"),
    "Ward": (-25, 2, 40, 34, U, 12, "ward"),
    "Chapel": (41, 2, 72, 34, U, 12, "chapel"),
}
HOLES = {("StairU", "floor"): (-69, 16, -42.6, 25.2), ("Stair", "ceil"): (-69, 16, -42.6, 25.2)}
RAMPS = [(-68.8, -42.7, 16.2, 25.2, 0, U)]
SOLIDS = [(-69, 15.6, U - 4, -42.6, 16, U + 3.4)]  # the railing upstairs
EXTRA = ["item_paper", "item_med", "item_ammo", "item_valve", "item_tape", "item_wardkey", "item_rifle", "matron_body", "matron_head", "matron_arm_l", "matron_arm_r",
         "matron_drip", "tomas"]

# id, wall axis, wall coordinate, centre along the wall, floor z, width, height, leaf, what it needs
DOORS = [
    ("Main", "y", -44.5, 0, 0, 9, 9, "gate_steel", "sealed"),
    ("LobbyCorr", "y", -9.5, 0, 0, 9.2, 8.4, "door_ward", None),
    ("Safe", "y", -9.5, -33, 0, 4.6, 8.4, "door_wood", None),
    ("Pharm", "y", -9.5, -59, 0, 4.6, 8.4, "door_wood", None),
    ("XRay", "y", -9.5, 33, 0, 4.6, 8.4, "door_metal", None),
    ("Morgue", "y", -9.5, 59, 0, 4.6, 8.4, "door_metal", None),
    ("Stair", "y", 1.5, -56, 0, 9, 9, "gate_steel", "power"),
    ("Theatre", "y", 1.5, -23, 0, 9.2, 8.4, "door_ward", None),
    ("Boiler", "y", 1.5, 10, 0, 4.6, 8.4, "door_metal", "boiler"),
    ("Garage", "y", 1.5, 50, 0, 9, 9, "gate_steel", "release"),
    ("Iso", "y", 1.5, -62, U, 4.6, 8.4, "door_metal", None),
    ("CorrU", "x", -39.5, 8, U, 4.6, 8.4, "door_wood", None),
    ("Ward", "x", -25.5, 18, U, 9.2, 8.4, "door_ward", "wardkey"),
    ("Chapel", "x", 40.5, 18, U, 9.2, 8.4, "door_wood", "matron"),
    ("Exit", "x", 72.5, 18, 0, 9, 9, "gate_steel", "end"),
]
WINDOWS = [("y", -44.5, x, 3, 5, 8) for x in (-13, 13, -52, -39, -27, 27, 39, 52, 65)] \
    + [("y", 34.5, x, U + 2.6, 5, 8) for x in (-32.5, -11, 1, 14, 24)] + [("x", -72.5, -9, U + 2.6, 5, 8)]

STYLES = {  # floor (material, colour, checker colour), lower wall, upper wall, ceiling, trim
    "lobby": (("Marble", col(158, 152, 134), col(84, 100, 92)), ("tile", col(106, 134, 120)), ("Plaster", col(172, 164, 138)), ("Plaster", col(160, 154, 134)), col(66, 84, 76)),
    "hall": (("CeramicTiles", col(156, 152, 134), col(116, 134, 122)), ("tile", col(112, 142, 126)), ("Plaster", col(166, 160, 136)), ("Plaster", col(154, 150, 132)), col(62, 82, 74)),
    "pharm": (("CeramicTiles", col(150, 144, 122), col(108, 88, 72)), ("tile", col(158, 150, 122)), ("Plaster", col(150, 158, 138)), ("Plaster", col(154, 150, 132)), col(84, 60, 44)),
    "break": (("WoodPlanks", col(120, 88, 60), None), ("wood", col(104, 70, 48)), ("Plaster", col(182, 160, 118)), ("Plaster", col(164, 154, 128)), col(88, 56, 38)),
    "xray": (("CeramicTiles", col(112, 122, 122), None), ("tile", col(84, 108, 112)), ("Plaster", col(122, 134, 132)), ("Plaster", col(126, 130, 124)), col(48, 64, 66)),
    "morgue": (("CeramicTiles", col(138, 146, 142), col(120, 128, 126)), ("tile", col(150, 162, 158)), ("CeramicTiles", col(142, 152, 146)), ("Plaster", col(126, 130, 122)), col(60, 72, 70)),
    "theatre": (("CeramicTiles", col(134, 150, 140), None), ("tile", col(98, 136, 122)), ("CeramicTiles", col(150, 164, 152)), ("Plaster", col(144, 148, 134)), col(58, 86, 78)),
    "machine": (("DiamondPlate", col(84, 86, 84), None), ("paint", col(108, 84, 50)), ("Brick", col(122, 100, 84)), ("Concrete", col(92, 90, 84)), col(50, 52, 50)),
    "base": (("Concrete", col(104, 102, 96), None), ("paint", col(84, 100, 94)), ("Brick", col(126, 118, 104)), ("Concrete", col(100, 98, 92)), col(52, 58, 56)),
    "cells": (("Concrete", col(110, 108, 98), None), ("paint", col(138, 146, 132)), ("Concrete", col(148, 146, 130)), ("Concrete", col(118, 116, 106)), col(64, 72, 68)),
    "ward": (("WoodPlanks", col(110, 88, 66), None), ("tile", col(124, 150, 134)), ("Plaster", col(168, 162, 140)), ("Plaster", col(156, 152, 134)), col(66, 88, 78)),
    "chapel": (("Slate", col(104, 102, 98), col(84, 82, 80)), ("wood", col(76, 50, 36)), ("Limestone", col(150, 142, 124)), ("WoodPlanks", col(82, 58, 42)), col(62, 40, 28)),
}

PROPS = []  # (kit piece, x, y, z, turn, solid)
SOLID = set("""desk cabinet cabinet_open locker bench pew filing_shelf radiator generator table sofa counter reception trunk recorder
column column_round barrel crate plant_dead fence street_lamp bed bed_dirty bed_sleeper gurney op_table med_cabinet drug_safe
xray_machine drawers drawers_open slab sink boiler ambulance altar organ recorder_reel statue tree_dead ward_desk oxygen screen""".split())


def put(kind, x, y, z=0, turn=0, solid=None):
    PROPS.append((kind, x, y, z, turn, kind in SOLID if solid is None else solid))


# lobby ------------------------------------------------------------------------------------------------------------------
put("reception", 0, -17)
put("crt", -4.2, -19.9, 2.64, 0)
put("phone", 4.4, -20.2, 2.64, 0)
put("office_chair", .5, -17.4, 0, 160)
for x in (-12, 12):
    for y in (-36, -23):
        put("column", x, y)
for x, y, t in ((-18, -30, 90), (18, -33, -90), (18, -20, -90)):
    put("pew", x, y, 0, t)
put("wall_clock", 0, -10.1, 11.5, 0)
put("corkboard", -13, -10, 0, 0)
put("plant_dead", -17.5, -12.5)
put("plant_dead", 17.5, -12.5)
put("wheelchair", -7, -33, 0, 150)
put("wheelchair", 14.8, -40.5, 0, -30)
put("gurney", 7.5, -30, 0, 64)
put("screen", -16, -21, 0, 70)
put("papers", -2, -26, .02)
put("papers", 4, -23, .02, 70)
put("debris", 3, -38, .02, 20)
put("cables", -6, -26, 20, 0)
put("filing_shelf", 9, -11.1, 0, 0)
for y in (-34, -20):
    put("lamp_tube", 0, y, 20, 90)
for y in (-39, -15):
    put("lamp_wall", -20, y, 7.5, 90)
    put("lamp_wall", 20, y, 7.5, -90)
# the long corridor
for x in (-60, -36, -12, 12, 36, 60):
    put("lamp_tube_dead" if x in (-36, 36) else "lamp_tube", x, -4, 12, 0)
put("gurney", -44, -6.6, 0, 86)
put("bed_dirty", -14.5, -6.4, 0, 90)
put("wheelchair", 18, -6.6, 0, 200)
put("iv_stand", -10, -6.6, 0, 0)
put("iv_stand", 22, -.6, 0, 40)
put("oxygen", 24.8, -.5, 0, 30)
put("oxygen", -69.6, -7.4, 0, 0)
put("bench", -36, .1, 0, 0)
put("bench", 24, -8.2, 0, 180)
put("body_bag", 66, -6.8, 0, 88)
put("body_bag", 66.4, -4.0, 0, 97)
put("body_bag", 67, -1.0, 0, 84)
put("screen", 40, -7, 0, 12)
put("debris", 38, -2, .02)
put("tiles_fallen", -36, -4, .02)
put("cables", 36, -3, 12)
put("papers", -28, -3, .02)
put("radiator", -20, -8.6, 0, 180)
put("radiator", 42, .6, 0, 0)
put("pipes", -66, -8, 12)
put("pipes", -50, -8, 12)
put("pipes", 48, -8, 12)
put("lamp_red", -56, 1.2, 9.7, 0)
put("lamp_red", 50, 1.2, 9.7, 0)
put("plant_dead", -70, -.6)
# pharmacy
for i, y in enumerate((-40, -36, -32, -28, -24)):
    put("med_cabinet", -71.2, y, 0, 90)
for x in (-67.4, -63.4):
    put("med_cabinet", x, -43.2, 0, 180)
put("drug_safe", -58.4, -42.9, 0, 180)
put("counter", -58, -22, 0, 0)
put("table", -52, -32, 0, 90)
put("chair_wood", -49.4, -32, 0, 80)
put("filing_shelf", -46.9, -18, 0, -90)
put("crate", -48.6, -41.5, 0, 9)
put("lamp_tube", -59, -30, 12, 0)
put("lamp_wall", -46, -26, 7, -90)
put("debris", -64, -31, .02)
put("papers", -56, -27, .02, 40)
put("tray", -66.5, -14.4, 0, 8)
# nurses' room: the only safe place
put("recorder", -42, -10.4, 0, 0)
put("trunk", -22.4, -26, 0, -90)
put("sofa", -43.2, -29, 0, 90)
put("ward_desk", -33, -35, 0, 0)
put("office_chair", -33, -32.6, 0, 10)
put("bed", -24, -38.5, 0, 180)
put("filing_shelf", -41.5, -42.9, 0, 180)
put("counter", -36, -42.8, 0, 180)
put("sink", -21, -19, 0, -90)
put("table", -38, -22, 0, 90)
put("chair_wood", -35.4, -22, 0, 100)
put("lamp_tube", -33, -26, 12, 0)
put("lamp_wall", -45, -19, 7, 90)
put("lamp_wall", -21, -32, 7, -90)
put("wall_clock", -44.9, -36, 9, 90)
put("corkboard", -26, -10, 0, 0)
put("plant_dead", -23, -12.4)
# x-ray
put("xray_machine", 34, -30, 0, 0)
put("xray_viewer", 45, -21, 0, -90)
put("xray_viewer", 21, -34, 0, 90)
put("desk", 26.5, -41, 0, 180)
put("crt", 25.4, -41.2, 2.82, -8)
put("office_chair", 26.5, -38, 0, 190)
put("screen", 39.5, -17, 0, 26)
put("wheelchair", 40.5, -38, 0, 70)
put("cabinet", 43.6, -42.8, 0, 180)
put("cabinet_open", 41.8, -42.8, 0, 180)
put("lamp_tube", 33, -20, 12, 0)
put("lamp_tube_dead", 33, -38, 12, 0)
put("papers", 28, -24, .02)
# morgue
put("drawers", 72, -38.6, 0, -90)
put("drawers", 72, -29.2, 0, -90)
put("drawers_open", 72, -21.5, 0, -90)
put("slab", 53.5, -33, 0, 0)
put("slab", 59.5, -33, 0, 0)
put("tray", 56.5, -37.6, 0, 0)
put("sink", 46, -27, 0, 90)
put("med_cabinet", 50, -43.2, 0, 180)
put("body_bag", 49.4, -15, 0, 10)
put("body_bag", 52.6, -15.4, 0, -6)
put("gurney", 48.4, -21.4, 0, 4)
put("lamp_tube", 57, -31, 12, 0)
put("lamp_tube", 57, -17, 12, 0)
put("duct", 58, -26, 12, 0)
put("lamp_red", 72, -14, 8.5, -90)
# stairs
put("stairs", -42.8, 20.7, U, 0, False)
for i in range(5):
    put("railing", -66.4 + i * 5, 15.8, U, 0)
put("lamp_tube", -56, 8, 12, 0)
put("lamp_tube", -56, 9, U + 12, 0)
put("oxygen", -41.4, 4, 0, 0)
put("oxygen", -41.6, 5.6, 0, 60)
put("screen", -67, 6, 0, 80)
put("bench", -50, 2.9, U, 180)
put("plant_dead", -70, 4, U)
put("papers", -54, 7, U + .02)
put("lamp_wall", -40, 13.4, U + 7, -90)
# theatre
put("op_table", -23, 19, 0, 0)
put("op_lamp", -23, 19, 12, 0)
put("tray", -18.6, 17.4, 0, 82)
put("tray", -27.6, 22, 0, 96)
put("iv_stand", -26.6, 16, 0, 0)
put("iv_stand", -20.2, 23.4, 0, 70)
for y in (9, 13, 17):
    put("med_cabinet", -38.2, y, 0, 90)
put("oxygen", -37.6, 23, 0, 0)
put("oxygen", -37.7, 24.6, 0, 80)
put("sink", -30, 34, 0, 0)
put("sink", -26.6, 34, 0, 0)
put("xray_viewer", -16, 34, 0, 0)
put("screen", -13, 13, 0, -60)
put("gurney", -11, 26, 0, 4)
put("body_bag", -33, 6.2, 0, 60)
put("lamp_tube", -31, 9, 12, 0)
put("lamp_tube_dead", -14, 9, 12, 0)
put("lamp_tube", -14, 28, 12, 0)
# boiler room
put("boiler", 9, 23, 0, 0)
put("generator", -2.4, 10.5, 0, 90)
put("breaker", 25.95, 10, 0, -90)
put("breaker", 25.95, 14, 0, -90)
put("fusebox", 17, 2, 0, 180)
for x, y in ((22, 30), (23.4, 27.6), (-5, 31), (-5.4, 28.6)):
    put("barrel", x, y, 0, x * 40)
put("crate", 22.6, 6.4, 0, 8)
put("lamp_tube", 4, 8, 12, 0)
put("lamp_tube", 18, 30, 12, 0)
put("lamp_red", 10, 2, 9.7, 180)
for x in (2, 14):
    put("pipes", x, 32.6, 12)
put("cables", 4, 14, 12)
put("debris", 2, 6, .02)
# garage
put("ambulance", 37, 21, 0, 180)
put("ambulance", 58, 27, 0, 96)
for x, y in ((29, 5), (31.4, 4.8), (70, 32)):
    put("barrel", x, y, 0, x * 33)
put("crate", 69.6, 5, 0, 12)
put("crate", 66.4, 4.8, 0, -6)
put("crate", 68, 4.9, 2.8, 20)
put("gurney", 44, 8, 0, 60)
put("oxygen", 28.5, 12, 0, 0)
put("oxygen", 28.6, 13.6, 0, 50)
put("lamp_tube", 38, 12, 12, 90)
put("lamp_tube", 62, 16, 12, 90)
put("lamp_red", 72, 18, 9.7, -90)
put("duct", 50, 10, 12)
put("pipes", 34, 32.6, 12)
put("pipes", 46, 32.6, 12)
# room 214
put("bed_dirty", -58, -14.6, U, 180)
put("iv_stand", -54.8, -17, U, 20)
put("table", -46, -14, U, 90)
put("chair_wood", -49, -14, U, 260)
put("chair_wood", -66.5, -4, U, 40)
put("cabinet_open", -41.2, -6, U, -90)
put("lamp_tube", -56, -8, U + 12, 0)
put("wall_clock", -56, -19.9, U + 8.6, 180)
put("papers", -52, -9, U + .02)
put("papers", -63, -11, U + .02, 60)
put("sink", -72, -2.6, U, 90)
put("radiator", -72.0, -14, U, 90)
# upper corridor
put("bed", -36.6, 26.5, U, 0)
put("bed_dirty", -28.4, 7, U, 180)
put("wheelchair", -29, 28, U, 130)
put("screen", -36.4, 17.6, U, 84)
put("lamp_tube", -32.5, 12, U + 12, 90)
put("lamp_tube_dead", -32.5, 26, U + 12, 90)
put("papers", -33, 14, U + .02)
put("lamp_red", -26, 18, U + 9.4, -90)
put("oxygen", -27.4, 31.6, U, 0)
# the night ward: sixteen beds, three feeding pumps on the north wall
for x, k in ((-22.4, 0), (-11.4, 2), (-5.4, 1), (.6, 2), (14.4, 2), (20.4, 0), (26.4, 1), (37.4, 2)):
    put(("bed", "bed_dirty", "bed_sleeper")[k], x, 29.7, U, 0)
for x, k in ((-21, 2), (-13, 0), (-5, 2), (3, 2), (11, 1), (19, 2), (27, 2), (35, 0)):
    put(("bed", "bed_dirty", "bed_sleeper")[k], x, 6.3, U, 180)
for x in (-17, 7.5, 32):
    put("pump", x, 34, U, 0)
for x, y in ((-8.4, 29.6), (17.4, 29.6), (-9, 6.4), (15, 6.4), (31, 6.4)):
    put("curtain", x, y, U, 90)
for x, y in ((-2.6, 27), (23.4, 27.4), (-17.8, 8.4), (6.8, 8.4), (22.8, 8.2)):
    put("iv_stand", x, y, U, x * 30)
for x in (-13, 8, 28):
    put("column_round", x, 18.6 if x != 8 else 17.4, U)
    put("lamp_tube", x + 3, 18, U + 12, 90)
put("ward_desk", 36, 20.6, U, -90)
put("tray", -19, 14.6, U, 20)
put("wheelchair", 22, 14, U, 240)
put("papers", 14, 20, U + .02)
put("wall_clock", 40, 12, U + 9, -90)
# chapel
put("altar", 67, 18, U, -90)
put("stained", 71.95, 18, U + 1.2, -90)
put("organ", 48.5, 34, U, 0)
put("recorder_reel", 64, 27.4, U, -70)
for x in (48.5, 53, 57.5):
    for y in (10.4, 25.4 if x > 53 else None):
        if y:
            put("pew", x, y, U, 90)
put("candles", 70, 9, U)
put("candles", 69.4, 29.6, U, 50)
put("candles", 61.6, 14.4, U, 130)
put("candles", 43, 4.4, U, 20)
put("lamp_wall", 52, 2, U + 7, 180)
put("lamp_wall", 62, 34, U + 7, 0)
put("plant_dead", 43, 31.6, U)

# what happened here
for k, x, y, z, t in (("drag", 2, -13, 0, 92), ("stain", 8, -28, 0, 30), ("drag", 30, -5, 0, 4), ("drag", 45, -4, 0, -6), ("stain", 57, -4, 0, 80), ("stain", -46, -3, 0, 10),
                      ("stain", -57, -33, 0, 200), ("drag", 59, -14, 0, 90), ("stain", 57, -24, 0, 140), ("stain", -19, 13, 0, 60), ("drag", -22, 8, 0, 88), ("stain", 6, 12, 0, 60),
                      ("stain", 47, 13, 0, 0), ("stain", -61, -9, U, 45), ("drag", -33, 21, U, 90), ("stain", -8, 17, U, 20), ("drag", 14, 14, U, 8), ("stain", 30, 23, U, 110),
                      ("stain", 60, 20, U, 10)):
    put(k, x, y, z + .01, t)
# drive in front of the house
put("statue", 0, -84)
put("ambulance", 24, -68, 0, 62)
put("wheelchair", -11, -60, .3, 24)
for x in (-46, -16, 16, 46):
    put("street_lamp", x, -62, 0, 0)
for i in range(16):
    x = -75 + i * 10
    if abs(x) > 8:
        put("fence", x, -106, 0, 0)
for x, y, t in ((-34, -74, 10), (-58, -66, 100), (38, -82, 200), (62, -70, 300), (-62, -92, 40), (58, -96, 160)):
    put("tree_dead", x, y, 0, t)
put("debris", 9, -58, .3)
put("gurney", -20, -66, 0, 40)

# lights: kind, x, y, z, colour, range, brightness, group (night = always, grid = with power, red = after the alarm), flicker
LIGHTS = []
WARM, COLD, MOON, REDL, SICK = (255, 206, 150), (206, 228, 214), (120, 150, 200), (255, 50, 36), (190, 226, 150)


def light(kind, x, y, z, c, r, b, group, flicker=0):
    LIGHTS.append((kind, x, y, z, c, r, b, group, flicker))


for y in (-34, -20):
    light("point", 0, y, 15.5, COLD, 34, .7, "grid")
light("point", -17.6, -39, 8.9, WARM, 24, .75, "night", 1)
light("point", 17.6, -15, 8.9, WARM, 24, .75, "night")
light("point", 0, -21, 7, WARM, 20, .7, "night")
for x, f in ((-60, 0), (-12, 1), (12, 0), (60, 2)):
    light("point", x, -4, 9.6, COLD, 28, .8, "night" if x in (-12, 60) else "grid", f)
light("point", -59, -30, 9.6, WARM, 28, .8, "grid")
light("point", -48.6, -26, 8.2, WARM, 22, .8, "night", 1)
light("point", -33, -26, 9.6, WARM, 32, 1.15, "night")
light("point", -34.7, -34.6, 4.6, SICK, 12, .7, "night")
light("point", 33, -20, 9.6, COLD, 28, .7, "grid", 1)
light("point", 43, -21, 5, (150, 200, 214), 22, .9, "night")
light("point", 23, -34, 5, (150, 200, 214), 20, .7, "night", 2)
light("point", 57, -31, 9.6, COLD, 28, .8, "night", 1)
light("point", 57, -17, 9.6, COLD, 24, .6, "grid")
light("point", -56, 8, 9.6, COLD, 26, .75, "grid")
light("point", -56, 9, U + 9.6, COLD, 28, .8, "night", 1)
light("point", -42.4, 13.4, U + 8.4, WARM, 18, .7, "night")
light("point", -23, 19, 7, (226, 240, 230), 26, 1.2, "night")
light("point", -31, 9, 9.6, COLD, 22, .6, "grid")
light("point", -14, 28, 9.6, COLD, 24, .6, "grid", 1)
light("point", 6.8, 17.6, 3.6, (255, 120, 44), 26, 1.3, "night", 1)
light("point", 4, 8, 9.6, WARM, 24, .7, "night", 2)
light("point", 18, 30, 9.6, WARM, 24, .7, "grid")
light("point", 38, 12, 9.6, COLD, 30, .9, "grid")
light("point", 62, 16, 9.6, COLD, 30, .9, "night", 1)
light("point", -56, -8, U + 9.4, SICK, 30, .9, "night", 2)
light("point", -32.5, 12, U + 9.4, COLD, 26, .8, "night", 1)
for x, f in ((-10, 0), (11, 1), (31, 0)):
    light("point", x, 18, U + 9.4, COLD, 30, .75, "grid", f)
for x in (-17, 7.5, 32):
    light("point", x, 31.6, U + 6.4, SICK, 16, .9, "night")
light("point", 34.4, 20.6, U + 4.6, SICK, 12, .7, "night")
light("point", 65, 18, U + 7, (255, 170, 110), 32, 1.1, "night")
light("point", 52, 4.4, U + 8.4, WARM, 22, .8, "night", 1)
light("point", 62, 31.6, U + 8.4, WARM, 20, .7, "night")
for p in PROPS:
    if p[0] == "lamp_red":
        a = math.radians(p[4])
        light("point", p[1] + math.sin(a) * 1.4, p[2] - math.cos(a) * 1.4, p[3] + .3, REDL, 22, 1.4, "red", 3)
for ax, c, at, sill, w, h in WINDOWS:
    if ax == "y" and c < 0 and abs(at) in (13, 52, 39):
        light("moon", at, c - 3, sill + 9, MOON, 34, 2.2, "night")
    elif ax == "y" and c > 0:
        light("moon_s", at, c + 3, sill + 8, MOON, 32, 2.0, "night")
    elif ax == "x":
        light("moon_e", c - 3, at, sill + 8, MOON, 32, 2.0, "night")
for x in (-46, -16, 16, 46):
    light("point", x, -65, 15.2, (255, 196, 124), 32, 1.5, "night", 1 if x == 16 else 0)
light("point", 0, -51.5, 10.5, (255, 190, 118), 19, 1.3, "night", 0)
light("point", 24, -62, 9, (70, 110, 255), 26, 1.8, "night", 2)

# markers: name, x, y, z, facing (degrees, 0 = north, 90 = west)
MARKS = [
    ("Street", 0, -76, 0, 0), ("Start", 0, -39, 0, 0), ("SafeSpawn", -33, -16, 0, 180), ("Save", -42, -11.6, 0, 0),
    ("Register", 0, -20.3, 2.78, 0), ("SafeBox", -58.4, -41, 2.6, 0), ("Valve", 53.5, -31.4, 3.0, 0), ("BoilerValve", 13.6, 18.2, 4.2, 0),
    ("Rifle", -18.6, 17.4, 3.0, 0), ("Tape", -46, -13.4, U + 2.8, 0), ("Pump1", -17, 32.6, U + 3.4, 0), ("Pump2", 7.5, 32.6, U + 3.4, 0),
    ("Pump3", 32, 32.6, U + 3.4, 0), ("Warden", 22, 15.4, U, 90), ("Arena", 0, 23, U, 0), ("Ines", 60.6, 21, U, 90), ("ExitZone", 66, 18, 0, 0),
    ("Doc_register", 4.6, -13.6, .06, 30), ("Doc_pharm", -58, -22, 3.32, 0), ("Doc_rest", -32.6, -35.2, 3.1, 0), ("Doc_xray", 27.6, -40.8, 2.84, 0),
    ("Doc_morgue", 56.5, -37.6, 3.02, 0), ("Doc_theatre", -27.6, 22, 3.02, 0), ("Doc_iso", -52, -9, U + .06, 0), ("Doc_chapel", 48.5, 31.6, U + 2.72, 0),
    ("H_corr1", -33, -2, 0, 0), ("H_corr2", 34, -3, 0, 0), ("H_pharm", -67, -19, 0, 0), ("H_xray", 28, -16, 0, 0), ("H_morgue1", 64.5, -34, 0, 0),
    ("H_morgue2", 55, -20, 0, 0), ("H_theatre1", -32, 28, 0, 0), ("H_theatre2", -13, 19, 0, 0), ("H_boiler", 18, 9, 0, 0), ("H_stair", -62, 8, 0, 0),
    ("H_stairu", -47, 9, U, 0), ("H_iso", -47, -8, U, 0), ("H_corru", -33, 22, U, 0), ("H_ward1", -20, 21, U, 0), ("H_ward2", 25, 21, U, 0),
    ("H_ward3", 15, 13, U, 0), ("H_lobby1", -5, -39, 0, 0), ("H_lobby2", 7, -40, 0, 0), ("H_garage1", 52, 8, 0, 0), ("H_garage2", 47, 28, 0, 0),
    ("L_lobby", 9, -12, 3.9, 0), ("L_pharm1", -55.6, -22, 3.32, 0), ("L_pharm2", -52, -31, 2.84, 0), ("L_pharm3", -66.5, -14.4, 3.02, 0),
    ("L_safe1", -36, -42.6, 3.32, 0), ("L_safe2", -38, -21, 2.84, 0), ("L_xray", 43.6, -42.6, 4.62, 0), ("L_morgue", 48.4, -21.4, 3.5, 0),
    ("L_theatre1", -11, 27.4, 3.5, 0), ("L_theatre2", -36, 27, .06, 0), ("L_boiler", 22.6, 6.4, 2.9, 0), ("L_garage", 66.4, 4.8, 2.9, 0),
    ("L_stairu", -51, 3.1, U + 1.7, 0), ("L_iso", -46, -15.2, U + 2.84, 0), ("L_corru", -34, 30, U + .06, 0), ("L_ward", 36, 22, U + 2.92, 0),
    ("L_chapel", 53, 10.4, U + 1.9, 0),
]


def outside(solid, grime, noise):
    """the drive, the front of the house and what stands behind it"""
    from mathutils import Vector
    m = Mesh(78)
    gravel, walk, brick, stone, grass = col(92, 86, 76), col(116, 112, 104), col(98, 84, 74), col(150, 144, 128), col(52, 58, 40)
    f = lambda s: (lambda u, v: .82 + noise.noise(Vector((u * .07, v * .07, s))) * .34 + noise.noise(Vector((u * .6, v * .6, s))) * .1)
    m.panel((-130, -150, -.05), (1, 0, 0), (0, 1, 0), 260, 106, grass, "Ground", 5, (), f(1))
    m.panel((-9, -150, .06), (1, 0, 0), (0, 1, 0), 18, 104, gravel, "Pebble", 3.4, (), f(2))
    m.panel((-54, -72, .1), (1, 0, 0), (0, 1, 0), 108, 16, gravel, "Pebble", 3.4, (), f(3))
    m.panel((-73, -56, .3), (1, 0, 0), (0, 1, 0), 146, 11, walk, "Pavement", 3.4, (), f(4))
    m.panel((-73, -56, 0), (1, 0, 0), (0, 0, 1), 146, .3, walk, "Concrete", 6)
    solid(-130, -150, -1, 130, -44, 0, "Ground")
    solid(-73, -56, -1, 73, -45, .3, "Pavement")
    # two wings and the middle of the front
    for x0, x1, h in ((-73, -21, 17), (-21, 21, 26), (21, 73, 17)):
        hs = [(w[2] - w[4] / 2 - x0, w[3], w[2] + w[4] / 2 - x0, w[3] + w[5]) for w in WINDOWS if w[0] == "y" and w[1] < 0 and x0 < w[2] < x1]
        mid = x0 == -21
        if mid:
            hs.append((16.5, 0, 25.5, 9))
        y = -45 if not mid else -45.7
        m.panel((x0, y, 0), (1, 0, 0), (0, 0, 1), x1 - x0, h, brick, "Brick", 3, hs, grime(x0))
        m.box((x0 + x1) / 2, y - .3, h - 1.4, x1 - x0 + .6, 1.4, .9, stone, "Limestone", .15)
        m.box((x0 + x1) / 2, y + .4, h - .5, x1 - x0, 1.6, 1.9, brick, "Brick", .05)
        if not mid:
            m.box((x0 + x1) / 2, y - .2, 0, x1 - x0, .7, 2.2, stone, "Limestone", .1)
        for q in hs:
            if q[1]:
                cx, w = x0 + (q[0] + q[2]) / 2, q[2] - q[0]
                m.prism([(cx - w / 2 - .7, q[3]), (cx + w / 2 + .7, q[3]), (cx + w / 2 + .3, q[3] + .8), (cx, q[3] + 1.7), (cx - w / 2 - .3, q[3] + .8)], y - .5, y, stone, "Limestone")
        k = max(2, round((x1 - x0) / 13))
        for i in range(k + 1):
            px = x0 + i * (x1 - x0) / k
            if not any(q[0] - .8 < px - x0 < q[2] + .8 for q in hs):
                m.box(px, y - .4, 0, 1.6, .9, h - 1.4, tuple(q * .9 for q in brick), "Brick", .06)
        if mid:
            m.panel((x0, y + .7, 0), (0, -1, 0), (0, 0, 1), .7, h, brick, "Brick", 3)
            m.panel((x1, y, 0), (0, 1, 0), (0, 0, 1), .7, h, brick, "Brick", 3)
    # round windows and the clock over the door
    for x in (-13, 13):
        m.push(x, -45.75, 18, rx=90)
        m.cyl(0, 0, 0, 2.2, .3, stone, "Limestone", 22)
        m.cyl(0, 0, .2, 1.7, .16, col(24, 30, 34), "Glass", 22)
        m.pop()
    m.push(0, -45.75, 21, rx=90)
    m.cyl(0, 0, 0, 2.6, .4, stone, "Limestone", 26)
    m.cyl(0, 0, .3, 2.1, .16, col(214, 200, 150), "Neon", 26)
    m.pop()
    for a, l in ((8, 1.7), (98, 1.2)):
        m.push(0, -46.26, 21, ry=a)
        m.box(0, 0, 0, .16, .06, l, col(20, 20, 22), "Metal")
        m.pop()
    m.prism([(-21.6, 27), (21.6, 27), (0, 37)], -46.6, -44, stone, "Limestone")
    m.prism([(-18, 27.6), (18, 27.6), (0, 35.6)], -46.8, -46.5, brick, "Brick")
    # portico
    for i in range(3):
        m.box(0, -48.6 + i * .9, .3 * i + .02, 17 - i * 1.2, 3.4, .3, stone, "Limestone", .06)
    for x in (-7.4, -5.4, 5.4, 7.4):
        m.lathe(x, -48.4, [(.8, .3), (.8, 1), (.6, 1.3), (.52, 10.6), (.8, 11.2), (.9, 11.6)], stone, "Limestone", 16)
    m.box(0, -47.9, 11.6, 18, 5, 1.5, stone, "Limestone", .15)
    m.box(0, -50.5, 11.8, 13, .2, 1.1, col(40, 44, 46), "Metal", .04)
    solid(-9, -50, 0, 9, -45, .62)
    solid(-8.4, -49.4, .3, -4.4, -47.4, 12)
    solid(4.4, -49.4, .3, 8.4, -47.4, 12)
    solid(-73, -46.4, 0, 73, -45, 37, "Brick")
    # the upper floor behind the front, with a roof and chimneys
    r = m.rng
    for x0, x1, y in ((-73, -40, -20.6), (-40, 73, 1)):
        m.panel((x0, y, 12), (1, 0, 0), (0, 0, 1), x1 - x0, 19, brick, "Brick", 4, (), grime(x0 + 7))
        x = x0 + 4
        while x < x1 - 3:
            m.box(x, y - .1, 19, 3.2, .3, 6, col(255, 196, 120) if r.random() < .1 else col(20, 26, 30), "Neon" if r.random() < .0 else "Glass")
            m.box(x, y - .2, 18.4, 4, .6, .5, stone, "Limestone")
            x += 7
        m.box((x0 + x1) / 2, y - .2, 30.4, x1 - x0 + 1, 1.6, 1, stone, "Limestone", .15)
        m.panel((x0 - 1, y - 1, 31.2), (1, 0, 0), (0, .62, .78), x1 - x0 + 2, 18, col(58, 56, 60), "Slate", 5, (), f(6))
    m.panel((-40, -20.6, 12), (0, 1, 0), (0, 0, 1), 21.6, 19, brick, "Brick", 4, (), grime(3))
    for x in (-60, -20, 22, 58):
        m.box(x, 8, 36, 3, 3, 13, brick, "Brick", .1)
        m.box(x, 8, 49, 3.6, 3.6, .8, stone, "Limestone", .1)
    # flat roofs of the ground floor, walls at the ends of the grounds
    m.panel((-73, -45, 13.1), (1, 0, 0), (0, 1, 0), 146, 47, col(60, 60, 62), "Slate", 6)
    for sx in (-80, 80):
        m.box(sx, -78, 0, 1.6, 66, 9, brick, "Brick", .08)
        m.box(sx, -78, 9, 2.2, 66, .7, stone, "Limestone", .1)
        solid(sx - 1, -112, 0, sx + 1, -44, 14)
    solid(-80, -107, 0, 80, -105, 14)
    for x in (-9, 9):  # gate posts
        m.box(x, -106, 0, 2.4, 2.4, 9, brick, "Brick", .08)
        m.lathe(x, -106, [(1.6, 9), (1.6, 9.5), (.6, 9.8), (.9, 10.6), (.7, 11.4), (.05, 11.8)], stone, "Limestone", 14)
    m.tube([(-8.4, -106, 9.4), (-4, -106, 11.6), (0, -106, 12.3), (4, -106, 11.6), (8.4, -106, 9.4)], .16, col(40, 42, 46), "Metal", 7)
    for i in range(9):  # one leaf of the gate still hangs
        m.box(1.0 + i * .85, -106.2, .4, .13, .13, 6.6 + math.sin(i / 8 * math.pi) * 1.2, col(40, 42, 46), "Metal")
    for z in (1, 6):
        m.box(4.4, -106.2, z, 7.4, .18, .2, col(40, 42, 46), "Metal")
    # wood behind the wall
    for i in range(34):
        x = -118 + i * 7.2 + r.uniform(-2, 2)
        h = r.uniform(20, 40)
        for k in range(3):
            m.cyl(x, -132 + r.uniform(-9, 9), h * .2 + k * h * .26, 5.4 - k * 1.5, h * .36, tuple(q * r.uniform(.6, 1) for q in col(26, 34, 30)), "Grass", 7, r2=.3, caps=False)
    return m
