"""Radio station on the mountain (chapter 3, "The Transmitter"). Studs, Z up, +Y = north. See hospital.py for the fields.
Ground floor: entrance hall, corridor, tape archive, crew room (safe), workshop, stairs, control room, passage, engine room,
cable store. Outside: the yard under the mast (the Cantor) and the cable railway. Bunker: corridor, voice vault, the hall of
valves, listening booth, studio (Jonas)."""
import math
from meshlib import col, Mesh
import kit_hospital, kit_transmitter, kit_matron, kit_cantor  # noqa: F401 (they put their pieces into the kit)
from kit_transmitter import lattice
from kit_station import vary

NAME = "Transmitter"
B = -16  # the bunker

ROOMS = {
    "Lobby": (-16, -40, 16, -14, 0, 14, "lobby"),
    "Corr": (-72, -13, 74, -4, 0, 12, "hall"),
    "Archive": (-72, -40, -42, -14, 0, 12, "archive"),
    "Safe": (-41, -40, -17, -14, 0, 12, "crew"),
    "Workshop": (17, -40, 39, -14, 0, 12, "machine"),
    "Stair": (40, -40, 74, -14, 0, 12, "hall"),
    "Control": (-72, -3, -20, 20, 0, 12, "control"),
    "Passage": (-19, -3, 9, 20, 0, 12, "base"),
    "Diesel": (10, -3, 46, 20, 0, 12, "machine"),
    "Store": (47, -3, 74, 20, 0, 12, "base"),
    "Yard": (-60, 21, 60, 86, 0, 24, "base"),
    "Cable": (61, 38, 92, 68, 0, 14, "base"),
    "StairB": (40, -40, 74, -14, B, 12, "bunker"),
    "CorrB": (-30, -25, 39, -16, B, 12, "bunker"),
    "Vault": (-30, -40, 39, -26, B, 12, "archive"),
    "Amp": (-10, -15, 39, 20, B, 12, "amp"),
    "Booth": (-30, -15, -11, 14, B, 12, "studio"),
    "Studio": (-62, -15, -31, 14, B, 12, "studio"),
}
OPEN = ("Yard",)
HOLES = {("Stair", "floor"): (43, -39.2, 69.4, -30), ("StairB", "ceil"): (43, -39.2, 69.4, -30)}
RAMPS = [(43.2, 69.3, -39.2, -30.2, B, 0)]
SOLIDS = [(43, -30, -4, 69.4, -29.6, 3.4),  # railing over the stairs
          (-60, 85, 0, 60, 87, 22), (-62, 20, 0, -60, 87, 22), (60, 20, 0, 62, 37, 22), (60, 69, 0, 62, 87, 22),  # the edge of the yard
          (-3.2, 52.8, 0, 3.2, 59.2, 3)]  # foot of the mast
EXTRA = ["item_paper", "item_med", "item_ammo", "item_crank", "item_lmg", "cantor_body", "cantor_head", "cantor_arm_l", "cantor_arm_r", "jonas"]

DOORS = [
    ("Main", "y", -40.5, 0, 0, 9, 9, "gate_steel", "sealed"),
    ("LobbyCorr", "y", -13.5, 0, 0, 9.2, 8.4, "door_wood", None),
    ("Archive", "y", -13.5, -57, 0, 4.6, 8.4, "door_wood", None),
    ("Safe", "y", -13.5, -29, 0, 4.6, 8.4, "door_wood", None),
    ("Workshop", "y", -13.5, 28, 0, 4.6, 8.4, "door_metal", None),
    ("Stair", "y", -13.5, 57, 0, 9, 9, "gate_steel", "power"),
    ("Control", "y", -3.5, -46, 0, 9.2, 8.4, "door_metal", None),
    ("Passage", "y", -3.5, -5, 0, 4.6, 8.4, "door_metal", None),
    ("Diesel", "y", -3.5, 28, 0, 4.6, 8.4, "door_metal", "diesel"),
    ("Store", "y", -3.5, 60, 0, 4.6, 8.4, "door_metal", None),
    ("Yard", "y", 20.5, -5, 0, 9, 9, "gate_steel", "yard"),
    ("Cable", "x", 60.5, 53, 0, 9, 9, "gate_steel", "railway"),
    ("Exit", "x", 92.5, 53, 0, 9, 9, "gate_steel", "end"),
    ("StairB", "x", 39.5, -20, B, 4.6, 8.4, "door_metal", None),
    ("Vault", "y", -25.5, 4, B, 4.6, 8.4, "door_metal", None),
    ("Amp", "y", -15.5, 14, B, 9.2, 8.4, "door_metal", None),
    ("Booth", "y", -15.5, -20, B, 4.6, 8.4, "door_metal", None),
    ("Studio", "x", -30.5, 0, B, 4.6, 8.4, "door_metal", "cantor"),
]
WINDOWS = [("y", -40.5, x, 3, 5, 6.5) for x in (-11, 11, -64, -50, -35, -23, 23, 33)] + [("y", 20.5, x, 3, 5, 6.5) for x in (-66, -54, -42, -30)]

STYLES = {  # floor (material, colour, checker colour), lower wall, upper wall, ceiling, trim
    "lobby": (("Slate", col(104, 104, 104), col(82, 84, 86)), ("wood", col(98, 64, 42)), ("Plaster", col(150, 146, 126)), ("Plaster", col(140, 138, 124)), col(70, 46, 32)),
    "hall": (("Slate", col(98, 100, 98), col(78, 82, 82)), ("paint", col(78, 100, 98)), ("Plaster", col(150, 146, 128)), ("Plaster", col(138, 136, 124)), col(48, 58, 58)),
    "archive": (("WoodPlanks", col(98, 74, 54), None), ("wood", col(88, 58, 40)), ("Plaster", col(138, 130, 106)), ("Plaster", col(136, 130, 112)), col(66, 42, 30)),
    "crew": (("WoodPlanks", col(122, 90, 62), None), ("wood", col(112, 76, 50)), ("Plaster", col(178, 154, 112)), ("WoodPlanks", col(120, 90, 62)), col(86, 56, 38)),
    "machine": (("DiamondPlate", col(82, 86, 86), None), ("paint", col(84, 98, 92)), ("Concrete", col(126, 124, 114)), ("Concrete", col(94, 94, 90)), col(50, 54, 54)),
    "control": (("CeramicTiles", col(112, 112, 104), col(96, 98, 92)), ("wood", col(92, 62, 42)), ("Plaster", col(134, 140, 128)), ("Plaster", col(120, 122, 114)), col(56, 44, 34)),
    "base": (("Concrete", col(102, 104, 102), None), ("paint", col(82, 98, 100)), ("Concrete", col(128, 128, 120)), ("Concrete", col(102, 102, 98)), col(50, 58, 60)),
    "bunker": (("Concrete", col(92, 96, 96), None), ("paint", col(70, 88, 86)), ("Concrete", col(116, 120, 114)), ("Concrete", col(90, 94, 92)), col(46, 54, 54)),
    "amp": (("DiamondPlate", col(74, 78, 80), None), ("paint", col(62, 78, 78)), ("Concrete", col(108, 112, 108)), ("Concrete", col(80, 84, 84)), col(44, 50, 52)),
    "studio": (("WoodPlanks", col(94, 68, 50), None), ("wood", col(82, 54, 38)), ("Plaster", col(104, 96, 84)), ("Plaster", col(92, 88, 80)), col(60, 40, 30)),
}

PROPS = []  # (kit piece, x, y, z, turn, solid)
SOLID = set("""desk cabinet cabinet_open locker locker_open bench pew filing_shelf radiator generator table sofa counter reception trunk recorder
column column_round barrel crate plant_dead fence street_lamp bunk valve_rack big_valve mix_desk tape_shelf tape_deck diesel cable_drum tool_bench
mast_model horn_mast dish tuner guy_anchor bullwheel server console safe rock fir""".split())


def put(kind, x, y, z=0, turn=0, solid=None):
    PROPS.append((kind, x, y, z, turn, kind in SOLID if solid is None else solid))


# entrance hall
put("mast_model", 0, -27)
put("reception", -9.4, -21, 0, 90)
put("phone", -9.4, -19, 2.64, 100)
put("office_chair", -12.6, -21, 0, 90)
put("pew", 15, -31, 0, -90)
put("pew", 15, -22, 0, -90)
put("wall_clock", 9, -14.1, 9, 0)
put("corkboard", -10, -14, 0, 0)
put("plant_dead", 14, -38.4)
put("plant_dead", -14.2, -38.4)
put("debris", 6, -35, .02, 30)
put("papers", -4, -20, .02)
put("papers", 4, -31, .02, 50)
put("lamp_tube", 0, -33, 14, 0)
put("lamp_tube_dead", 0, -20, 14, 0)
for y in (-36, -18):
    put("lamp_wall", 16, y, 6.5, -90)
put("lamp_wall", -16, -30, 6.5, 90)
# corridor
for x in (-60, -36, -12, 14, 40, 64):
    put("lamp_tube_dead" if x in (-36, 40) else "lamp_tube", x, -8.5, 12, 0)
put("cable_drum", -68, -8.6, 0, 80)
put("filing_shelf", -36, -4.9, 0, 0)
put("bench", 14, -4.7, 0, 0)
put("bench", -12, -12.3, 0, 180)
put("server", 44.6, -5.4, 0, 0)
put("server", 47.1, -5.4, 0, 0)
put("crate", 70.6, -11, 0, 14)
put("crate", 70.9, -6.4, 0, -8)
put("tiles_fallen", -36, -9, .02)
put("cables", 40, -8, 12)
put("papers", -24, -8, .02)
put("papers", 20, -9, .02, 80)
put("lamp_red", 57, -12.9, 9.8, 180)
put("lamp_red", -46, -4.1, 9.8, 0)
put("plaque", -17, -4, 0, 0)
put("radiator", 9.6, -12.6, 0, 180)
for x in (-60, -44, 34, 50):
    put("pipes", x, -12.1, 12)
# tape archive
for x in (-67, -59.6, -52.2):
    put("tape_shelf", x, -31, 0, 0)
    put("tape_shelf", x, -24.4, 0, 180)
put("tape_shelf", -43.2, -33, 0, -90)
put("tape_shelf", -43.2, -26, 0, -90)
put("safe", -68.6, -16.2, 0, 0)
put("desk", -49, -37.4, 0, 180)
put("crt", -50.4, -37.6, 2.82, -8)
put("office_chair", -49, -34.4, 0, 190)
put("tape_deck", -62, -38.6, 0, 180)
put("lamp_tube", -60, -27.6, 12, 0)
put("lamp_wall", -72, -19, 7, 90)
put("papers", -62, -27.6, .02)
put("papers", -48, -21, .02, 30)
put("debris", -66, -20, .02)
# crew room: the safe place
put("recorder", -38, -14.4, 0, 0)
put("trunk", -18.4, -20, 0, -90)
put("bunk", -39.2, -35.6, 0, 0)
put("bunk", -33.4, -35.6, 0, 0)
put("sofa", -18.8, -28, 0, -90)
put("table", -24, -28, 0, 90)
put("counter", -23, -38.8, 0, 180)
put("filing_shelf", -40.2, -23, 0, 90)
put("chair_wood", -28, -27, 0, 70)
put("plant_dead", -19, -36)
put("wall_clock", -40.9, -29, 8.6, 90)
put("corkboard", -23, -14, 0, 0)
put("lamp_tube", -29, -26, 12, 0)
put("lamp_wall", -17, -24, 7, -90)
put("lamp_wall", -41, -19, 7, 90)
# workshop
put("tool_bench", 33, -14.1, 0, 0)
put("tool_bench", 17.1, -22.7, 0, 90)
put("cable_drum", 36, -36.6, 0, 20)
put("barrel", 19, -34, 0, 10)
put("barrel", 19.4, -36.6, 0, 50)
put("crate", 37, -26, 0, 5)
put("crate", 36.8, -26.2, 2.8, 25)
put("table", 27, -28, 0, 0)
put("mic_boom", 24, -37, 0, 120)
put("lamp_tube", 28, -27, 12, 0)
put("lamp_wall", 39, -20, 7, -90)
put("papers", 24, -22, .02)
put("duct", 28, -34, 12, 0)
# stairs
put("stairs", 69.2, -34.7, 0, 0, False)
for i in range(5):
    put("railing", 45.6 + i * 5, -29.8, 0, 0)
put("lamp_tube", 57, -21, 12, 0)
put("lamp_tube", 57, -21, B + 12, 0)
put("locker", 40.9, -26, 0, 90)
put("locker_open", 40.9, -24, 0, 90)
put("locker", 40.9, -22, 0, 90)
put("papers", 60, -24, .02)
put("lamp_wall", 74, -20, 7, -90)
put("crate", 71, -17, B, 10)
put("barrel", 72, -20.4, B, 10)
put("barrel", 71.4, -23, B, 70)
put("debris", 60, -20, B + .02)
put("lamp_red", 40, -20, B + 9.6, 90)
# control room
put("mix_desk", -46, 12.4, 0, 0)
put("office_chair", -47.4, 8.6, 0, 170)
put("office_chair", -43.6, 8.2, 0, 210)
put("console", -68.4, 8, 0, 180)
put("console", -68.4, 14.8, 0, 180)
for x in (-24, -26.5, -29):
    put("server", x, 18.6, 0, 0)
put("tape_deck", -33, 18.6, 0, 0)
put("tape_deck", -58.6, 18.4, 0, 0)
put("table", -30, 4, 0, 0)
put("chair_wood", -30, 7, 0, 190)
put("whiteboard", -20.1, 10, 0, -90)
put("wall_speaker", -40, 20, 9.0, 0)
put("wall_speaker", -52, 20, 9.0, 0)
put("cabinet", -70.8, -1.4, 0, 180)
put("cabinet_open", -68.9, -1.4, 0, 180)
put("lamp_tube", -58, 6, 12, 0)
put("lamp_tube", -34, 6, 12, 0)
put("papers", -50, 5, .02)
put("papers", -38, 10, .02, 60)
put("tiles_fallen", -60, 3, .02)
# passage to the yard
put("locker", -18.1, 4, 0, 90)
put("locker", -18.1, 6, 0, 90)
put("locker_open", -18.1, 8, 0, 90)
put("cable_drum", 4.6, 15, 0, 0)
put("crate", 6.4, 1, 0, 12)
put("fence", 5, 8.4, 0, 0)
put("lamp_tube", -5, 7, 12, 90)
put("lamp_red", -5, 19.9, 9.8, 0)
put("pipes", -12, 18.6, 12)
put("bench", -18.0, 14, 0, 90)
# engine room
put("diesel", 27, 12, 0, 0)
put("fusebox", 14, -2.9, 0, 180)
put("breaker", 45.95, 4, 0, -90)
put("breaker", 45.95, 8, 0, -90)
for x, y in ((12, 17), (12.4, 14.4), (14.6, 18), (43, 18)):
    put("barrel", x, y, 0, x * 40)
put("tool_bench", 39, -2.9, 0, 180)
put("lamp_tube", 20, 4, 12, 0)
put("lamp_tube", 38, 6, 12, 0)
put("duct", 28, 4, 12, 90)
put("debris", 18, 5, .02)
put("lamp_red", 28, -3, 9.8, 180)
# cable store
put("cable_drum", 52, 4, 0, 30)
put("cable_drum", 50.4, 11, 0, 0)
put("cable_drum", 69.6, 15.4, 0, 60)
put("filing_shelf", 73.2, 5, 0, -90)
put("filing_shelf", 60, 19.2, 0, 0)
put("filing_shelf", 54, 19.2, 0, 0)
put("table", 63, 10, 0, 15)
put("crate", 71, -.8, 0, 0)
put("lamp_tube", 60, 8, 12, 0)
put("lamp_tube_dead", 68, 8, 12, 0)
put("papers", 58, 5, .02)
# bunker corridor
for x in (-20, 4, 28):
    put("lamp_tube" if x != 4 else "lamp_tube_dead", x, -20.5, B + 12, 0)
for x in (-24, -8, 24, 36):
    put("pipes", x, -24.2, B + 12)
put("bench", -6, -16.8, B, 0)
put("server", 24, -17.4, B, 0)
put("server", 26.5, -17.4, B, 0)
put("crate", -27.4, -23, B, 14)
put("cables", 4, -20, B + 12)
put("papers", 10, -21, B + .02)
put("lamp_red", -20, -16.1, B + 9.8, 0)
put("on_air", 14, -16.05, B + 9.6, 0)
# voice vault
for x in (-26, -19, -12, -5, 13, 20, 27, 34):
    put("tape_shelf", x, -38.9, B, 180)
for x in (-22, -14, 14, 22, 30):
    put("tape_shelf", x, -31.4, B, 0)
put("tape_deck", 4, -38.8, B, 180)
put("table", -4, -33, B, 0)
put("chair_wood", -4, -30.2, B, 200)
put("lamp_tube", -18, -34.6, B + 12, 0)
put("lamp_tube", 4, -33, B + 12, 0)
put("lamp_tube_dead", 22, -34.6, B + 12, 0)
put("papers", 1, -30, B + .02)
put("papers", -10, -29, B + .02, 40)
# hall of valves
for i, y in enumerate((-10.5, -4.1, 2.3, 8.7, 15.1)):
    put("valve_rack", 37.2, y, B, -90)
    if i != 2:
        put("valve_rack", -8.2, y, B, 90)
put("big_valve", 14.5, 4, B, 0)
put("tuner", 4, -5, B, 0)
put("tuner", 25, -5, B, 0)
put("tuner", 14.5, 15.8, B, 0)
for x in (2, 27):
    for y in (4, 13):
        put("column_round", x, y, B)
for x in (5, 24):
    put("lamp_tube", x, 8, B + 12, 90)
put("cables", 14, 4, B + 12, 0)
put("cables", 14, 10, B + 12, 90)
put("duct", 14, 17.4, B + 12, 0)
put("papers", 10, -8, B + .02)
put("lamp_red", 14, 19.9, B + 9.8, 0)
# listening booth
put("mix_desk", -23.6, 4.6, B, 90)
put("booth_glass", -30, 9, B, 90)
put("office_chair", -19.6, 4.6, B, 260)
put("office_chair", -20, 8.4, B, 290)
put("tape_deck", -14, 12.9, B, 0)
put("tape_deck", -18.4, 12.9, B, 0)
put("on_air", -30, 0, B + 9.2, 90)
put("wall_speaker", -11, 8, B + 7.4, -90)
put("foam_wall", -11, -4, B, -90)
put("foam_wall", -11, -10.4, B, -90)
put("lamp_tube", -20, 0, B + 12, 0)
put("sofa", -28.6, -11, B, 90)
put("papers", -17, -3, B + .02)
# studio: six chairs, five of them empty
for x in (-57, -50.6, -44.2, -37.8):
    put("foam_wall", x, 14, B, 0)
    put("foam_wall", x, -15, B, 180)
for y in (-9, -2.6, 3.8, 10.2):
    put("foam_wall", -62, y, B, 90)
put("foam_wall", -31, -8, B, -90)
put("booth_glass", -31, 9, B, -90)
for i in range(6):
    a = math.radians(-30 + i * 48)
    x, y = -48 + math.cos(a) * 8, 1 + math.sin(a) * 8
    put("office_chair", x, y, B, math.degrees(a) + 90)
    if i != 2:
        put("mic_boom", -48 + math.cos(a) * 5, 1 + math.sin(a) * 5, B, math.degrees(a) + 180)
put("tape_deck", -34, -13.2, B, 180)
put("recorder_reel", -58.6, -11.6, B, 40)
put("lamp_tube_dead", -48, 1, B + 12, 0)
put("lamp_wall", -46, 14, B + 9, 0)
put("lamp_wall", -46, -15, B + 9, 180)
put("papers", -45, -3, B + .02)
put("papers", -51, 4, B + .02, 70)
# yard
for x, y in ((-40, 66), (40, 70), (-30, 33)):
    put("horn_mast", x, y, 0, 0)
put("guy_anchor", 0, 80, 0, 180)
put("guy_anchor", -34, 47, 0, 60)
put("guy_anchor", 33, 46, 0, -60)
put("dish", -51, 77, 0, 40)
put("dish", 49, 78, 0, -20)
put("dish", -52, 30, 0, 120)
put("cable_drum", 22, 30, 0, 24)
put("crate", 28, 26, 0, 10)
put("crate", 30.8, 26.6, 0, -14)
put("crate", 29.2, 26.2, 2.8, 30)
put("barrel", 14, 25, 0, 0)
put("barrel", 16.4, 24.6, 0, 40)
put("street_lamp", -18, 28, 0, 180)
put("street_lamp", 46, 34, 0, 180)
put("street_lamp", -56, 54, 0, 90)
put("debris", 12, 44, .02)
put("debris", -20, 72, .02, 100)
put("bench", -12, 22.1, 0, 180)
for x, y in ((-55, 64), (55, 29), (20, 82), (-20, 82.6)):
    put("rock", x, y, 0, x * 7, True)
# cable railway
put("cable_car", 80, 53, 0, -90, False)
put("bullwheel", 70, 63, 0, 0)
put("console", 64.6, 41.4, 0, 90)
put("bench", 62, 62, 0, 90)
put("crate", 89.6, 40.4, 0, 8)
put("barrel", 87, 40, 0, 8)
put("lamp_tube", 70, 53, 14, 90)
put("lamp_tube", 86, 46, 14, 0)
put("lamp_red", 61, 53, 9.8, 90)

for k, x, y, z, t in (("drag", 0, -17, 0, 90), ("stain", -8, -8, 0, 20), ("drag", -44, -8, 0, 5), ("stain", 28, -8, 0, 70), ("stain", 26, -24, 0, 120), ("stain", -56, -20, 0, 10),
                      ("drag", -46, 3, 0, 80), ("stain", -28, 9, 0, 45), ("stain", 60, 5, 0, 0), ("drag", 57, -18, 0, 88), ("stain", 56, -22, B, 60), ("drag", 16, -20, B, 4),
                      ("stain", -14, -20, B, 90), ("stain", 6, -28, B, 0), ("drag", 14, -11, B, 90), ("stain", 22, 10, B, 40), ("stain", -20, -8, B, 10), ("stain", -52, -4, B, 80),
                      ("drag", -5, 26, 0, 90), ("stain", 10, 62, 0, 30), ("stain", -24, 54, 0, 10)):
    put(k, x, y, z + .03, t)
# the mountain in front of the house and around the yard
for x, y, t in ((-30, -60, 0), (-52, -56, 40), (34, -58, 80), (56, -62, 120), (-70, -70, 10), (74, -74, 60), (-40, -92, 30), (30, -94, 0), (62, -98, 20), (-84, -48, 0), (90, -50, 70),
                (-72, 40, 0), (-78, 62, 60), (-70, 82, 20), (-46, 98, 0), (-20, 102, 50), (10, 98, 90), (38, 101, 10), (68, 92, 40), (100, 80, 0), (104, 34, 60), (84, 28, 30)):
    put("fir", x, y, 0, t, False)
for x, y, t in ((-44, -70, 30), (46, -72, 200), (-66, -88, 90), (80, -60, 10), (-68, 52, 0), (-66, 72, 70), (-34, 93, 10), (26, 94, 100), (54, 94, 0), (78, 80, 40), (98, 66, 0), (99, 40, 80), (-14, -100, 0), (12, -101, 60)):
    put("rock", x, y, -.6, t, False)
for x in (-16, 18):
    put("street_lamp", x, -57, 0, 0)
put("dish", -22, -50, 0, 200, False)
for i in range(6):
    if i not in (2, 3):
        put("fence", -25 + i * 10, -84, 0, 0)

LIGHTS = []
WARM, COLD, MOON, REDL, VALVE = (255, 206, 150), (206, 222, 226), (126, 152, 206), (255, 50, 36), (255, 146, 66)


def light(kind, x, y, z, c, r, b, group, flicker=0):
    LIGHTS.append((kind, x, y, z, c, r, b, group, flicker))


light("point", 0, -33, 10.4, COLD, 28, .7, "grid")
light("point", 13.6, -18, 7.8, WARM, 22, .8, "night")
light("point", -13.6, -30, 7.8, WARM, 24, .8, "night", 1)
for x, f in ((-60, 0), (-12, 0), (14, 1), (64, 2)):
    light("point", x, -8.5, 9.4, COLD, 28, .75, "night" if x in (-12, 64) else "grid", f)
light("point", -60, -27.6, 9.4, WARM, 26, .8, "night", 1)
light("point", -48, -34, 6, (150, 200, 190), 16, .7, "night")
light("point", -29, -26, 9.4, WARM, 32, 1.15, "night")
light("point", 28, -27, 9.4, WARM, 28, .8, "night", 2)
light("point", 57, -21, 9.4, COLD, 28, .8, "grid")
light("point", 57, -21, B + 9.4, COLD, 28, .8, "night", 1)
light("point", 46, -34, B + 7, REDL, 16, .5, "night")
light("point", -58, 6, 9.4, COLD, 28, .7, "grid")
light("point", -34, 6, 9.4, COLD, 28, .7, "grid", 1)
light("point", -46, 11, 6, (255, 220, 160), 22, .9, "night")
light("point", -66, 11, 5, (255, 170, 90), 18, .7, "night", 1)
light("point", -5, 7, 9.4, COLD, 28, .8, "night", 1)
light("point", 20, 4, 9.4, WARM, 26, .7, "night", 2)
light("point", 38, 6, 9.4, WARM, 26, .8, "grid")
light("point", 60, 8, 9.4, COLD, 28, .8, "night")
for x, f in ((-20, 0), (28, 1)):
    light("point", x, -20.5, B + 9.4, COLD, 28, .75, "night" if x > 0 else "grid", f)
light("point", -18, -34.6, B + 9.4, WARM, 28, .8, "night", 1)
light("point", 4, -33, B + 9.4, WARM, 26, .8, "grid")
light("point", 14.5, .4, B + 7.5, VALVE, 38, 1.5, "grid", 1)
light("point", 14.5, 1, B + 4.5, VALVE, 24, .5, "night", 1)
for y in (-7, 9):
    light("point", 33.4, y, B + 5, VALVE, 22, 1.0, "grid")
    light("point", -4.4, y, B + 5, VALVE, 22, 1.0, "grid", 1 if y > 0 else 0)
light("point", -20, 0, B + 9.4, WARM, 26, .8, "night")
light("point", -28.4, 0, B + 8.4, REDL, 16, .9, "night")
light("point", -46, 11.6, B + 10, WARM, 28, .8, "night")
light("point", -49, 3.6, B + 7.6, (255, 206, 150), 17, 1.5, "night")  # on Jonas
light("point", -46, -12.6, B + 10, WARM, 26, .7, "night", 1)
light("point", 70, 53, 11, WARM, 30, 1.0, "night")
light("point", 86, 47, 11, COLD, 26, .8, "night", 1)
for x, y, dx, dy, f in ((-18, 28, 0, 3, 0), (46, 34, 0, 3, 1), (-56, 54, 3, 0, 0)):
    light("point", x + dx, y + dy, 15, (255, 214, 160), 44, 1.7, "night", f)
light("point", 0, 50, 13, (160, 184, 230), 60, 1.2, "night")
light("point", 26, 74, 13, (160, 184, 230), 50, .9, "night")
light("point", 5, 66, 9, (255, 176, 110), 26, 1.6, "night", 1)  # where the Cantor waits
light("point", 0, 56, 30, REDL, 50, 1.0, "night", 0)
for p in PROPS:
    if p[0] == "lamp_red":
        a = math.radians(p[4])
        light("point", p[1] + math.sin(a) * 1.4, p[2] - math.cos(a) * 1.4, p[3] + .3, REDL, 22, 1.4, "red", 3)
for ax, c, at, sill, w, h in WINDOWS:
    if c < 0 and at in (-11, 11, -50, 23):
        light("moon", at, c - 3, sill + 8, MOON, 32, 2.0, "night")
    elif c > 0 and at in (-66, -42):
        light("moon_s", at, c + 3, sill + 8, MOON, 32, 2.0, "night")
for x in (-16, 18):
    light("point", x, -60, 15.2, (255, 196, 124), 34, 1.5, "night", 1 if x > 0 else 0)
light("point", 0, -46.5, 11, (255, 200, 130), 20, 1.3, "night")

MARKS = [
    ("Street", 0, -72, 0, 0), ("Start", 0, -36, 0, 0), ("SafeSpawn", -29, -20, 0, 180), ("Save", -38, -15.6, 0, 0),
    ("Log", -46, 10.4, 3.0, 0), ("SafeBox", -68.6, -18.4, 2.6, 0), ("Crank", 63, 10, 2.9, 20), ("Engine", 21, 10, 3.0, 0),
    ("Lmg", -4, -33, B + 2.9, 20), ("Dial1", 4, -4.97, B + 4.6, 0), ("Dial2", 25, -4.97, B + 4.6, 0), ("Dial3", 14.5, 15.83, B + 4.6, 0),
    ("Horn1", -40, 64.4, 3.4, 0), ("Horn2", 40, 68.4, 3.4, 0), ("Horn3", -30, 31.4, 3.4, 0),
    ("Warden", 0, 72, 0, 180), ("Arena", 0, 40, 0, 0), ("Ines", -51, 8.6, B, 180), ("ExitZone", 73, 53, 0, 0),
    ("Doc_log", 4, -20.4, .06, 30), ("Doc_plaque", -13.2, -5.4, .06, 0), ("Doc_archive", -48, -37.2, 2.84, 0), ("Doc_rest", -24, -26.4, 2.84, 0),
    ("Doc_shop", 27, -28, 2.84, 10), ("Doc_vault", 4, -37.9, B + 3.36, 0), ("Doc_tuning", -30, 4, 2.84, 0), ("Doc_booth", -24.4, 1.4, B + 3.0, 90), ("Doc_studio", -44, -6, B + .06, 0),
    ("H_corr1", -40, -8, 0, 0), ("H_corr2", 40, -8, 0, 0), ("H_arch1", -55, -20, 0, 0), ("H_arch2", -48, -30, 0, 0), ("H_ctrl1", -60, 12, 0, 0), ("H_ctrl2", -30, 13, 0, 0),
    ("H_shop", 24, -32, 0, 0), ("H_store", 66, 5, 0, 0), ("H_diesel", 38, 3, 0, 0), ("H_pass", -5, 13, 0, 0), ("H_lobby", 6, -24, 0, 0), ("H_stair", 50, -20, 0, 0),
    ("H_stairb", 60, -21, B, 0), ("H_corrb1", -10, -21, B, 0), ("H_corrb2", 28, -21, B, 0), ("H_vault1", -20, -35, B, 0), ("H_vault2", 26, -35, B, 0),
    ("H_amp1", 2, 10, B, 0), ("H_amp2", 28, 8, B, 0), ("H_booth", -17, -10, B, 0), ("H_yard1", -45, 40, 0, 0), ("H_yard2", 45, 58, 0, 0), ("H_yard3", 12, 76, 0, 0), ("H_yard4", 30, 38, 0, 0),
    ("H_cable", 86, 60, 0, 0),
    ("L_lobby", 15, -31, 1.9, 0), ("L_corr", 14, -5.1, 1.7, 0), ("L_arch", -67, -36, .06, 0), ("L_safe1", -23, -38.6, 3.32, 0), ("L_safe2", -24, -29.6, 2.84, 0), ("L_shop", 33.6, -15.6, 3.2, 0),
    ("L_ctrl1", -31.2, 4, 2.84, 0), ("L_ctrl2", -70.8, -1.6, 4.62, 0), ("L_pass", 6.4, 1, 2.9, 0), ("L_diesel", 39.6, -1.5, 3.2, 0), ("L_store", 71, -.8, 2.9, 0),
    ("L_stairb", 71, -17, B + 2.9, 0), ("L_vault", -18.6, -28, B + .06, 0), ("L_amp1", 14.5, -8, B + .06, 0), ("L_amp2", 35, 18, B + .06, 0), ("L_booth", -28.6, -11, B + 1.9, 0),
    ("L_yard1", 28, 26, 2.9, 0), ("L_yard2", -12, 22.4, 1.7, 0), ("L_cable", 62.2, 62, 1.7, 0),
]


def outside(solid, grime, noise):
    """snow, the front of the house, the yard with its mast, the wall and the rocks around it"""
    from mathutils import Vector
    m = Mesh(79)
    snow, dirt, conc, dark, brick = col(150, 158, 170), col(84, 80, 76), col(122, 122, 116), col(58, 62, 64), col(104, 86, 76)
    f = lambda s, a=.8: (lambda u, v: a + noise.noise(Vector((u * .06, v * .06, s))) * .3 + noise.noise(Vector((u * .5, v * .5, s))) * .1)

    def ground(x0, y0, x1, y1, z, way):
        """snow with trodden paths"""
        def k(u, v):
            x, y = x0 + u, y0 + v
            g = .82 + noise.noise(Vector((x * .06, y * .06, 3))) * .25 + noise.noise(Vector((x * .4, y * .4, 5))) * .14
            t = 0
            for a, b, c, d in way:  # how far inside a path, with a ragged edge
                q = min(x - a, c - x, y - b, d - y) + noise.noise(Vector((x * .22, y * .22, 9))) * 5
                t = max(t, min(1, max(0, q / 4 + .3)))
            return tuple(g * (1 - t + t * w / s) for w, s in zip(dirt, snow))
        m.panel((x0, y0, z), (1, 0, 0), (0, 1, 0), x1 - x0, y1 - y0, snow, "Snow", 2.6 if way else 8, (), k)
    ground(-130, -150, 130, -40.6, -.05, [(-7, -110, 7, -46), (-26, -64, 28, -54)])
    ground(-60, 21, 60, 86, 0, [(-12, 21, 2, 48), (-34, 44, 60, 58), (-12, 48, 12, 66), (28, 48, 44, 70), (-42, 44, -30, 66)])
    ground(-130, 86, 130, 150, -.1, [])
    ground(-130, -40.6, -72.6, 86, -.1, [])
    ground(92.6, -40.6, 130, 86, -.1, [])
    ground(74.6, -40.6, 92.6, 37, -.1, [])
    ground(60, 21, 74.6, 37, -.1, [])
    ground(60, 69, 92.6, 86, -.1, [])
    solid(-130, -150, -1, 130, -40, 0, "Snow")
    solid(-61, 20.9, -1, 61, 87, 0, "Snow")

    def front(o, u, w, h, holes, seed, mat="Concrete", c=conc):
        m.panel(o, u, (0, 0, 1), w, h, c, mat, 3, holes, grime(seed))
    # south front: a low concrete house with a tower over the entrance
    for x0, x1, h in ((-73, -17, 15), (-17, 17, 21), (17, 75, 15)):
        hs = [(w[2] - w[4] / 2 - x0, w[3], w[2] + w[4] / 2 - x0, w[3] + w[5]) for w in WINDOWS if w[1] < 0 and x0 < w[2] < x1]
        mid = x0 == -17
        if mid:
            hs.append((12.5, 0, 21.5, 9))
        y = -41 if not mid else -41.7
        front((x0, y, 0), (1, 0, 0), x1 - x0, h, hs, x0)
        m.box((x0 + x1) / 2, y - .3, h - 1, x1 - x0 + .8, 1.8, 1.1, dark, "Concrete", .12)
        m.box((x0 + x1) / 2, y - .5, h + .1, x1 - x0 + .8, 2.0, .35, snow, "Snow", .12)
        m.box((x0 + x1) / 2, y - .2, 0, x1 - x0, .7, 1.6, dark, "Concrete", .1)
        for q in hs:
            if q[1]:
                m.box(x0 + (q[0] + q[2]) / 2, y - .25, q[1] - .5, q[2] - q[0] + 1, .7, .4, dark, "Concrete", .06)
                m.box(x0 + (q[0] + q[2]) / 2, y - .25, q[3], q[2] - q[0] + 1, .7, .5, dark, "Concrete", .06)
        for i in range(int((x1 - x0) // 14) + 1):
            px = min(x1 - .6, x0 + .6 + i * 14)
            if not any(q[0] - .7 < px - x0 < q[2] + .7 for q in hs):
                m.box(px, y - .3, 0, 1.2, .8, h - 1, tuple(q * .92 for q in conc), "Concrete", .08)
        if mid:
            m.panel((x0, y + .8, 0), (0, -1, 0), (0, 0, 1), .8, h, conc, "Concrete", 3)
            m.panel((x1, y, 0), (0, 1, 0), (0, 0, 1), .8, h, conc, "Concrete", 3)
            for sx, t in ((x0, 1), (x1, -1)):
                m.panel((sx, -20 if t > 0 else y, 14), (0, -t, 0), (0, 0, 1), 21.7, h - 14, conc, "Concrete", 4, (), grime(4))
            m.panel((x0, -20, h), (1, 0, 0), (0, -1, 0), 34, 21.7, dark, "Concrete", 6)
            m.panel((x0, y, h), (1, 0, 0), (0, 1, 0), 34, 21.7, snow, "Snow", 6, (), f(4))
    m.box(0, -44.6, 10, 15, 6.4, .7, dark, "Concrete", .1)  # roof over the door
    m.box(0, -44.6, 10.7, 14.8, 6.2, .3, snow, "Snow", .1)
    for x in (-6.6, 6.6):
        m.box(x, -47, 0, .8, .8, 10, conc, "Concrete", .08)
        solid(x - .5, -47.5, 0, x + .5, -46.5, 10)
    # sign without words: waves going out from a mast
    m.push(0, -41.95, 15.6)
    m.box(0, 0, -1.4, .3, .2, 3.6, col(200, 60, 44), "Metal", .03)
    for i in range(3):
        for s in (-1, 1):
            r = 1.2 + i * .9
            m.tube([(s * r * math.cos(a), -.05, 1.6 + r * math.sin(a)) for a in (-.8, -.4, 0, .4, .8)], .14, col(200, 60, 44), "Metal", 7)
    m.pop()
    solid(-73, -42.6, 0, -4.5, -41, 21, "Concrete")
    solid(4.5, -42.6, 0, 75, -41, 21, "Concrete")
    solid(-4.5, -42.6, 9, 4.5, -41, 21, "Concrete")
    # roofs and the ends of the house
    m.panel((-73, -41, 15), (1, 0, 0), (0, 1, 0), 56, 62, snow, "Snow", 6, (), f(5))
    m.panel((17, -41, 15), (1, 0, 0), (0, 1, 0), 58, 62, snow, "Snow", 6, (), f(6))
    m.panel((-17, -20, 15), (1, 0, 0), (0, 1, 0), 34, 41, snow, "Snow", 6, (), f(7))
    front((-73, 21, 0), (0, -1, 0), 62, 15, (), 11)
    front((75, -41, 0), (0, 1, 0), 62, 15, (), 12)
    # north front, seen from the yard
    hs = [(75 - (w[2] + w[4] / 2), w[3], 75 - (w[2] - w[4] / 2), w[3] + w[5]) for w in WINDOWS if w[1] > 0] + [(75.5, 0, 84.5, 9)]
    front((75, 21, 0), (-1, 0, 0), 148, 15, sorted(hs), 13)
    m.box(1, 21.3, 14, 149, 1.6, 1.1, dark, "Concrete", .12)
    m.box(1, 21.4, 15.1, 149, 1.8, .35, snow, "Snow", .12)
    for x in (-60, -36, -24, -14, 6, 20, 34, 48):
        m.box(x, 21.2, 0, 1.3, .8, 14, tuple(q * .92 for q in conc), "Concrete", .08)
    for q in hs:
        if q[1]:
            m.box(75 - (q[0] + q[2]) / 2, 21.25, q[3], q[2] - q[0] + 1, .7, .5, dark, "Concrete", .06)
    m.tube([(29.4, 14, 14.9), (29.4, 14, 22), (29.4, 14.6, 23)], .5, col(104, 66, 48), "Metal", 11)  # exhaust of the engine
    # wall round the yard: panels, posts, wire
    def wall(x0, y0, x1, y1):
        n = max(1, round(math.hypot(x1 - x0, y1 - y0) / 8))
        for i in range(n):
            a, b = i / n, (i + 1) / n
            cx, cy = x0 + (x1 - x0) * (a + b) / 2, y0 + (y1 - y0) * (a + b) / 2
            l = math.hypot(x1 - x0, y1 - y0) / n
            m.push(cx, cy, 0, rz=math.degrees(math.atan2(y1 - y0, x1 - x0)))
            m.box(0, 0, -.4, l - .5, .5, 9 + m.rng.uniform(-.3, .3), vary(m, conc, .82, 1.05), "Concrete", .06)
            m.box(-l / 2, 0, -.4, .9, .9, 10, dark, "Concrete", .08)
            m.box(0, 0, 8.7, l - .6, .8, .3, snow, "Snow", .1)
            m.tube([(-l / 2, 0, 9.6), (-l / 2, -.8, 11.2)], .07, dark, "Metal", 5)
            for z in (.35, .75):
                m.tube([(-l / 2, -.8 * z, 9.6 + 1.6 * z), (0, -.8 * z, 9.45 + 1.6 * z), (l / 2, -.8 * z, 9.6 + 1.6 * z)], .035, col(96, 96, 98), "Metal", 4)
            m.pop()
    wall(-60.4, 21, -60.4, 86)
    wall(-60, 86.4, 60, 86.4)
    wall(60.4, 86, 60.4, 69)
    wall(60.4, 37, 60.4, 21)
    # house of the cable railway, open to the valley
    front((60, 69, 0), (0, -1, 0), 32, 16, [(11.5, 0, 20.5, 9)], 14, "Brick", brick)
    front((93, 69, 0), (-1, 0, 0), 33, 16, (), 15, "Brick", brick)
    front((60, 37, 0), (1, 0, 0), 33, 16, (), 16, "Brick", brick)
    front((93, 37, 0), (0, 1, 0), 32, 16, [(11.5, 0, 20.5, 9)], 17, "Brick", brick)
    m.box(76.5, 53, 16, 35, 34, .7, dark, "Concrete", .1)
    m.box(76.5, 53, 16.7, 34.6, 33.6, .5, snow, "Snow", .2)
    solid(60, 37, 9, 60.4, 69, 22, "Brick")
    m.tube([(93, 51, 11.6), (130, 51, 4)], .12, col(40, 40, 42), "Metal", 6)
    # the mast
    m.box(0, 56, 0, 6.4, 6.4, 3, conc, "Concrete", .2, .86)
    lattice(m, 0, 56, 3, 108, 1.9, 24, .17, col(176, 50, 40), col(196, 194, 184))
    for z in (30, 57, 84, 111):
        m.lathe(0, 56, [(.2, z), (.6, z + .2), (.7, z + .8), (.5, z + 1.3), (.1, z + 1.5)], col(255, 46, 34), "Neon", 12)
        m.cyl(0, 56, z - .3, 2.3, .3, dark, "Metal", 14)
    m.cyl(0, 56, 111, .16, 14, col(150, 150, 150), "Metal", 7, r2=.05)
    for k, (x, y) in enumerate(((0, 79.6), (-33.6, 47.2), (32.6, 46.2))):
        for z in (30, 57, 84):
            a, b = Vector((0, 56, z)), Vector((x, y, 3.2))
            pts = [a.lerp(b, i / 6) - Vector((0, 0, math.sin(i / 6 * math.pi) * 1.4)) for i in range(7)]
            m.tube(pts, .06, col(66, 66, 70), "Metal", 4)
    # ridges against the sky
    for i in range(40):
        a = i / 40 * math.tau
        r = m.rng.uniform(118, 128)
        x, y = math.cos(a) * r, math.sin(a) * r * 1.12 - 4
        if y > -100 or abs(x) > 26:
            h = m.rng.uniform(16, 44)
            m.push(x, y, -2, rz=math.degrees(a) + m.rng.uniform(-20, 20))
            n, w, d = 5, m.rng.uniform(16, 26), m.rng.uniform(10, 16)
            base = [(d * math.cos(k / n * math.tau) * m.rng.uniform(.8, 1.2), w * math.sin(k / n * math.tau) * m.rng.uniform(.8, 1.2), 0) for k in range(n)]
            mid = [(p[0] * .5, p[1] * .55, h * m.rng.uniform(.5, .68)) for p in base]
            for k in range(n):
                j = (k + 1) % n
                g = vary(m, col(96, 100, 110), .5, .8)
                m.face([base[k], base[j], mid[j], mid[k]], g, "Slate")
                m.face([mid[k], mid[j], (0, 0, h)], vary(m, snow, .7, .95), "Snow")
            m.pop()
    for x in (-84, 84):  # the road is all that is open in front
        solid(x - 1, -112, 0, x + 1, -40, 20)
    solid(-84, -112, 0, 84, -110, 20)
    return m
