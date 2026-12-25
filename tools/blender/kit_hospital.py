"""Reusable kit of St. Halden Hospital (chapter 2). Same rules as kit_station.py: origin = middle of the foot, wall pieces
face -Y. All designs are original. The pieces land in the same KIT table, a level takes what it names."""
import math
from meshlib import Mesh, col
from kit_station import kit, vary, W, M, P, F, C, BRASS, IRON, STEEL, RED, BLACK, PAPER, BONE, RUST, WALNUT, OAK, CREAM

F = P  # the engine's Fabric is a dark tartan: hospital linen and curtains look right without it

SIGN = col(38, 122, 96)  # the hospital's own green sign (not the emblem of the Red Cross)
ENAMEL, LINEN, MINT, SCRUB = col(196, 200, 188), col(188, 182, 162), col(126, 158, 142), col(92, 126, 118)
BLOOD, DRIED = col(74, 14, 12), col(58, 20, 16)
GLASS = col(140, 164, 156)


def frame_bed(m, tilt=0):
    """iron bed, head at +Y"""
    for y, h in ((3.6, 4.3), (-3.6, 3.2)):
        for x in (-1.55, 1.55):
            m.cyl(x, y, 0, .09, h, ENAMEL, M, 8)
            m.lathe(x, y, [(.05, h), (.15, h + .1), (.14, h + .25), (.02, h + .32)], BRASS, M, 8)
        m.tube([(-1.55, y, h - .1), (0, y, h + .35), (1.55, y, h - .1)], .07, ENAMEL, M, 6)
        for i in range(5):
            m.cyl(-1.05 + i * .525, y, 1.5, .045, h - 1.45 + (.3 if i == 2 else .16), ENAMEL, M, 6)
        m.cyl(-1.55, y, 1.5, .06, 3.1, ENAMEL, M, 6, axis="x")
    for x in (-1.55, 1.55):
        m.box(x, 0, 1.42, .14, 7.2, .2, ENAMEL, M)
    m.box(0, 0, 1.46, 3.0, 7.0, .1, IRON, M)


@kit
def bed():
    m = Mesh(101)
    frame_bed(m)
    m.box(0, 0, 1.56, 2.9, 6.9, .62, LINEN, F, .16)
    m.box(0, 2.7, 2.14, 2.2, 1.2, .42, BONE, F, .19)
    m.box(0, -1.0, 2.1, 3.04, 4.7, .16, col(122, 138, 134), F, .07)
    m.box(0, 1.35, 2.14, 3.06, .8, .18, LINEN, F, .07)
    m.box(-1.5, -1.0, 1.2, .1, 4.5, .95, col(122, 138, 134), F, .04)
    return m


@kit
def bed_dirty():
    m = Mesh(102)
    frame_bed(m)
    m.push(0, 0, 0, rz=2)
    m.box(0, 0, 1.56, 2.9, 6.9, .62, tuple(q * .8 for q in LINEN), F, .16)
    m.pop()
    pts = [(math.cos(i / 14 * math.tau) * .95 * m.rng.uniform(.75, 1.15), .3 + math.sin(i / 14 * math.tau) * 1.5 * m.rng.uniform(.75, 1.15), 2.2) for i in range(14)]
    m.face(pts, BLOOD, P)
    m.push(.7, -2.6, 2.1, rz=24)
    m.box(0, 0, 0, 1.9, 1.5, .24, col(122, 138, 134), F, .11)
    m.pop()
    m.push(1.75, -1.8, .02, rz=70)
    m.box(0, 0, 0, 2.4, 1.2, .2, col(112, 128, 124), F, .09)
    m.pop()
    for y in (-1.9, 1.2):  # leather straps
        m.box(-.9, y, 2.17, 1.4, .34, .05, col(84, 54, 38), F)
        m.tube([(1.5, y, 2.1), (1.9, y - .1, 1.6), (1.8, y + .1, .9)], .06, col(84, 54, 38), F, 5)
    return m


@kit
def bed_sleeper():
    """somebody under the sheet"""
    m = Mesh(103)
    frame_bed(m)
    m.box(0, 0, 1.56, 2.9, 6.9, .62, LINEN, F, .16)
    m.box(0, 2.7, 2.14, 2.2, 1.2, .42, BONE, F, .19)
    m.lathe(0, 2.35, [(.05, 2.4), (.42, 2.5), (.52, 2.85), (.4, 3.15), (.05, 3.25)], LINEN, F, 12)
    m.box(0, .9, 2.1, 1.7, 1.9, .8, LINEN, F, .36)
    m.box(0, -.7, 2.1, 1.5, 1.9, .62, LINEN, F, .29)
    m.box(0, -2.2, 2.1, 1.2, 1.7, .5, LINEN, F, .23)
    m.box(0, -3.0, 2.1, .9, .4, .85, LINEN, F, .17)
    m.box(0, -.4, 2.06, 3.05, 6.0, .14, LINEN, F, .06)
    m.box(1.5, -.4, 1.1, .1, 5.8, 1.0, LINEN, F, .04)
    return m


@kit
def curtain():
    """ceiling rail 7 long with a half-drawn curtain; origin on the floor under the middle"""
    m = Mesh(104)
    m.cyl(-3.5, 0, 9.1, .05, 7, STEEL, M, 6, axis="x")
    for x in (-3.4, 3.4):
        m.cyl(x, 0, 9.1, .04, 2.8, STEEL, M, 6)
    n = 22
    for i in range(n):
        f = lambda k: (-3.4 + k * .2, math.sin(k * 1.7) * .19, )
        (x0, y0), (x1, y1) = f(i), f(i + 1)
        for zz in ((1.0, 5), (5, 9)):
            k = .82 + .2 * math.cos(i * 1.7 + .8)
            c = tuple(q * k for q in MINT)
            m.face([(x0, y0, zz[0]), (x1, y1, zz[0]), (x1, y1, zz[1]), (x0, y0, zz[1])], c, F, True)
            m.face([(x1, y1 + .02, zz[0]), (x0, y0 + .02, zz[0]), (x0, y0 + .02, zz[1]), (x1, y1 + .02, zz[1])], c, F, True)
    return m


@kit
def iv_stand():
    m = Mesh(105)
    for i in range(5):
        a = i / 5 * math.tau
        m.tube([(0, 0, .4), (math.cos(a) * .85, math.sin(a) * .85, .16)], .05, STEEL, M, 5)
        m.cyl(math.cos(a) * .85, math.sin(a) * .85 - .05, .1, .1, .1, BLACK, P, 7, axis="y")
    m.cyl(0, 0, .3, .055, 6.2, STEEL, M, 8)
    m.tube([(-.55, 0, 6.35), (-.5, 0, 6.6), (.5, 0, 6.6), (.55, 0, 6.35)], .035, STEEL, M, 5)
    m.box(-.5, 0, 5.1, .56, .2, 1.1, col(170, 176, 140), "Glass", .08)
    m.box(.5, 0, 5.3, .5, .18, .95, col(120, 26, 22), "Glass", .08)
    m.tube([(-.5, 0, 5.1), (-.55, .1, 4), (-.2, .3, 2.8), (-.9, .5, 1.6), (-1.1, .2, .1)], .025, col(190, 190, 170), P, 4)
    return m


@kit
def wheelchair():
    m = Mesh(106)
    dark = col(56, 40, 34)
    for s in (-1, 1):
        ring = [(s * 1.05, math.cos(i / 20 * math.tau) * 1.15 + .3, 1.2 + math.sin(i / 20 * math.tau) * 1.15) for i in range(21)]
        m.tube(ring, .07, BLACK, P, 6)
        for i in range(8):
            a = i / 8 * math.tau
            m.tube([(s * 1.05, .3, 1.2), (s * 1.05, .3 + math.cos(a) * 1.1, 1.2 + math.sin(a) * 1.1)], .018, STEEL, M, 4)
        m.cyl(s * 1.05 - .12, .3, 1.2, .13, .24, STEEL, M, 10, axis="x")
        m.cyl(s * .8 - .06, -1.5, .35, .35, .12, BLACK, P, 12, axis="x")
        m.tube([(s * .85, 1.0, 1.6), (s * .85, 1.15, 4.0), (s * .85, 1.7, 4.05)], .06, STEEL, M, 6)
        m.tube([(s * .85, 1.05, 2.9), (s * .85, -.8, 2.9), (s * .85, -.9, 1.7)], .055, STEEL, M, 6)
        m.box(s * .85, .1, 2.93, .24, 1.3, .12, dark, F, .05)
        m.tube([(s * .7, -.9, 1.7), (s * .6, -1.7, .5)], .05, STEEL, M, 6)
        m.box(s * .45, -1.85, .42, .7, .7, .06, STEEL, M)
    m.box(0, .1, 1.62, 1.75, 1.9, .14, dark, F, .06)
    m.push(0, 1.08, 1.75, rx=-6)
    m.box(0, 0, 0, 1.7, .1, 2.1, dark, F, .04)
    m.pop()
    return m


@kit
def gurney():
    """steel stretcher, along Y"""
    m = Mesh(107)
    for x in (-1.1, 1.1):
        for y in (-2.7, 2.7):
            m.cyl(x, y, .5, .06, 2.4, STEEL, M, 6)
            m.cyl(x - .07, y, .26, .26, .14, BLACK, P, 10, axis="x")
            m.cyl(x, y, .3, .05, .3, IRON, M, 6)
        m.cyl(x, -2.7, 1.1, .05, 5.4, STEEL, M, 6, axis="y")
        m.tube([(x * 1.15, -2.2, 3.0), (x * 1.15, -2.1, 3.7), (x * 1.15, 2.1, 3.7), (x * 1.15, 2.2, 3.0)], .05, STEEL, M, 6)
    m.box(0, 0, 2.85, 2.5, 6.6, .16, STEEL, M, .05)
    m.box(0, 0, 3.0, 2.2, 6.3, .4, col(60, 74, 70), F, .14)
    m.push(.3, -1.2, 3.38, rz=8)
    m.box(0, 0, 0, 2.3, 3.0, .14, LINEN, F, .06)
    m.pop()
    m.box(1.25, -1.4, 2.0, .08, 2.4, 1.4, LINEN, F, .03)
    return m


@kit
def body_bag():
    m = Mesh(108)
    c = col(38, 42, 44)
    m.box(0, 1.9, 0, 1.3, 1.5, .95, c, F, .42)
    m.box(0, .2, 0, 1.9, 2.6, 1.15, c, F, .5)
    m.box(0, -2.0, 0, 1.4, 2.6, .85, c, F, .38)
    for i in range(13):
        m.box(0, 2.2 - i * .4, .98 if i < 3 else 1.12 if i < 8 else .84, .1, .22, .05, STEEL, M)
    m.box(.5, 2.4, .5, .5, .02, .3, PAPER, P)
    return m


@kit
def op_table():
    m = Mesh(109)
    m.box(0, 0, 0, 2.1, 3.0, .3, STEEL, M, .08)
    m.cyl(0, 0, .3, .55, 1.7, STEEL, M, 16)
    m.cyl(0, 0, 1.4, .72, .5, IRON, M, 16)
    for y, l, rx in ((0, 3.4, 0), (2.75, 2.0, 0), (-2.8, 2.2, 0)):
        m.push(0, y, 2.15 if rx == 0 else 2.0, rx=rx)
        m.box(0, 0, 0, 2.3, l, .16, STEEL, M, .04)
        m.box(0, 0, .16, 2.15, l - .1, .3, col(42, 50, 50), F, .1)
        m.pop()
    for s in (-1, 1):
        m.box(s * 1.75, 1.1, 2.3, 1.4, .55, .16, STEEL, M, .04)
        m.box(s * 1.75, 1.1, 2.46, 1.35, .5, .14, col(42, 50, 50), F, .06)
        m.box(s * 1.9, 1.1, 2.6, .24, .66, .05, col(84, 54, 38), F)
    pts = [(math.cos(i / 12 * math.tau) * .8 * m.rng.uniform(.6, 1.2), math.sin(i / 12 * math.tau) * 1.2 * m.rng.uniform(.6, 1.2), 2.63) for i in range(12)]
    m.face(pts, BLOOD, P)
    return m


@kit
def op_lamp():
    """surgical lamp, origin at the ceiling"""
    m = Mesh(110)
    m.cyl(0, 0, -.3, .5, .3, ENAMEL, M, 14)
    m.cyl(0, 0, -2.4, .1, 2.2, ENAMEL, M, 8)
    m.tube([(0, 0, -2.3), (1.0, .2, -2.5), (1.1, .2, -3.2), (0, 0, -3.7)], .09, ENAMEL, M, 8)
    m.lathe(0, 0, [(1.9, -4.35), (1.95, -4.2), (1.5, -3.75), (.5, -3.55), (.1, -3.5)], ENAMEL, M, 22)
    for i in range(6):
        a = i / 6 * math.tau
        m.cyl(math.cos(a) * 1.2, math.sin(a) * 1.2, -4.42, .36, .1, col(236, 246, 240), "Neon", 12)
    m.cyl(0, 0, -4.42, .42, .1, col(236, 246, 240), "Neon", 14)
    m.cyl(0, 0, -4.8, .07, .5, STEEL, M, 8)
    return m


@kit
def tray():
    """instrument trolley"""
    m = Mesh(111)
    for x in (-.95, .95):
        for y in (-.6, .6):
            m.cyl(x, y, .2, .05, 3.0, STEEL, M, 6)
            m.cyl(x - .04, y, .12, .12, .08, BLACK, P, 8, axis="x")
    for z in (1.0, 2.9):
        m.box(0, 0, z, 2.1, 1.4, .08, STEEL, M, .03)
        for s in (-1, 1):
            m.box(0, s * .68, z + .08, 2.1, .05, .12, STEEL, M)
    for i in range(6):
        m.push(-.75 + i * .26, m.rng.uniform(-.1, .1), 2.98, rz=90 + m.rng.uniform(-14, 14))
        m.box(0, 0, 0, .8, .05, .035, col(186, 190, 192), M)
        m.box(.38, 0, 0, .18, .1, .03, col(186, 190, 192) if i % 3 else DRIED, M)
        m.pop()
    m.lathe(.7, -.35, [(.12, 3.0), (.3, 3.05), (.34, 3.25), (.3, 3.27)], ENAMEL, M, 12)
    for i in range(3):
        m.cyl(-.6 + i * .5, .1, 1.08, .14, .5, (col(110, 70, 34), GLASS, col(80, 104, 84))[i], "Glass", 10)
    return m


@kit
def med_cabinet():
    """tall cabinet with glass doors"""
    m = Mesh(112)
    m.box(0, .55, 0, 3.6, .1, 7.2, ENAMEL, M)
    for x in (-1.75, 1.75):
        m.box(x, 0, 0, .1, 1.2, 7.2, ENAMEL, M, .02)
    for z in (0, 1.9, 3.1, 4.3, 5.5, 7.1):
        m.box(0, 0, z, 3.5, 1.15, .1, ENAMEL, M)
    m.box(0, -.58, .1, 3.5, .08, 1.75, ENAMEL, M, .03)
    m.box(-.2, -.66, .9, .08, .08, .4, BRASS, M)
    tones = (col(116, 72, 34), col(150, 168, 150), col(70, 96, 110), col(188, 180, 150), col(96, 40, 34))
    for z in (2.0, 3.2, 4.4, 5.6):
        x = -1.5
        while x < 1.45:
            r, h = m.rng.uniform(.1, .19), m.rng.uniform(.4, .85)
            if m.rng.random() < .78:
                y = m.rng.uniform(-.25, .3)
                c = tones[m.rng.randrange(5)]
                m.cyl(x + r, y, z, r, h, c, "Glass" if m.rng.random() < .7 else P, 9)
                m.cyl(x + r, y, z + h, r * .55, .12, BLACK, P, 7)
                m.box(x + r, y - r - .005, z + h * .25, r * 1.1, .01, h * .4, PAPER, P)
            x += r * 2 + .08
    for x in (-.88, .88):
        for a, b, c, d in ((x, 2.0, 1.7, .1), (x, 7.0, 1.7, .1)):
            m.box(a, -.6, b, c, .08, d, ENAMEL, M)
        for dx in (-.82, .82):
            m.box(x + dx, -.6, 2.0, .09, .08, 5.1, ENAMEL, M)
    m.box(.88, -.6, 2.1, 1.6, .03, 4.9, GLASS, "Glass")
    return m


@kit
def drug_safe():
    """narcotics cabinet with a number lock, 3 wide, on a plinth"""
    m = Mesh(113)
    m.box(0, 0, 0, 3.2, 1.9, .5, IRON, M, .04)
    m.box(0, 0, .5, 3.0, 1.8, 4.2, SCRUB, M, .08)
    m.box(0, -.92, .75, 2.6, .1, 3.7, tuple(q * 1.15 for q in SCRUB), M, .05)
    m.box(.7, -1.0, 2.2, .75, .1, 1.1, IRON, M, .03)
    for r in range(4):
        for q in range(3):
            m.box(.48 + q * .22, -1.06, 2.32 + r * .23, .16, .04, .16, CREAM, P, .02)
    m.cyl(-.55, -1.25, 2.6, .3, .25, STEEL, M, 14, axis="y")
    for i in range(3):
        a = i / 3 * math.tau
        m.tube([(-.55, -1.3, 2.6), (-.55 + math.cos(a) * .55, -1.3, 2.6 + math.sin(a) * .55)], .05, STEEL, M, 6)
    m.box(-.3, -.99, 3.75, 1.5, .03, .45, col(206, 190, 120), P)
    m.box(-.62, -1.01, 3.86, .08, .02, .24, SIGN, P)
    m.box(-.62, -1.01, 3.94, .24, .02, .08, SIGN, P)
    return m


@kit
def xray_viewer():
    """light box on the wall with three plates"""
    m = Mesh(114)
    m.box(0, -.18, 3.6, 5.6, .36, 2.9, ENAMEL, M, .05)
    for i in range(3):
        x = -1.8 + i * 1.8
        m.box(x, -.37, 3.85, 1.6, .03, 2.4, col(150, 186, 196), "Neon")
        m.box(x, -.4, 3.9, 1.46, .02, 2.26, col(30, 44, 52), P)
        bone = col(176, 200, 204)
        if i == 0:  # ribs
            m.box(x, -.42, 4.1, .1, .02, 1.8, bone, P)
            for k in range(6):
                for s in (-1, 1):
                    m.tube([(x, -.42, 5.6 - k * .24), (x + s * .4, -.42, 5.62 - k * .24), (x + s * .52, -.42, 5.4 - k * .24)], .03, bone, P, 4)
        elif i == 1:  # a skull with something at the back of it
            m.push(x, -.42, 5.1, rx=90)
            m.cyl(0, 0, 0, .52, .02, bone, P, 18)
            m.cyl(.2, -.1, .012, .1, .02, col(30, 44, 52), P, 10)
            m.cyl(-.2, -.1, .012, .1, .02, col(30, 44, 52), P, 10)
            m.cyl(.1, .3, .012, .16, .02, col(240, 250, 250), "Neon", 6)
            m.pop()
            m.box(x, -.42, 4.35, .5, .02, .35, bone, P)
        else:  # a hand
            m.box(x, -.42, 4.3, .5, .02, .6, bone, P)
            for k in range(5):
                m.push(x - .3 + k * .15, -.42, 4.85, ry=-16 + k * 8)
                m.box(0, 0, 0, .07, .02, .7 if k else .45, bone, P)
                m.pop()
    return m


@kit
def xray_machine():
    m = Mesh(115)
    m.box(0, 0, 0, 3.2, 8, .3, IRON, M, .06)
    m.box(0, 0, .3, 1.4, 3.4, 2.1, ENAMEL, M, .1)
    m.box(0, 0, 2.4, 2.9, 7.4, .24, ENAMEL, M, .06)
    m.box(0, 0, 2.64, 2.7, 7.2, .12, BLACK, P, .04)
    m.box(-2.4, 1.8, 0, .9, .9, 8.6, ENAMEL, M, .08)
    m.box(-1.2, 1.8, 6.5, 2.8, .7, .7, ENAMEL, M, .08)
    m.lathe(.1, 1.8, [(.55, 4.7), (.62, 5.2), (.8, 5.6), (.85, 7.0), (.6, 7.4)], SCRUB, M, 16)
    m.cyl(.1, 1.8, 4.62, .42, .1, col(180, 220, 220), "Neon", 14)
    m.tube([(-.2, 1.8, 7.4), (-.8, 2.2, 8.3), (-2.4, 2.1, 8.6)], .1, BLACK, P, 6)
    m.tube([(.3, 1.8, 7.4), (.4, 2.5, 8.2), (-2.3, 2.4, 8.5)], .1, BLACK, P, 6)
    return m


@kit
def drawers():
    """morgue wall: 3 x 3 cold drawers, 9 wide, facing -Y"""
    m = Mesh(116)
    m.box(0, -1.4, 0, 9.3, 2.8, 9.2, col(120, 128, 126), M, .06)
    for r in range(3):
        for q in range(3):
            x, z = -3.0 + q * 3.0, .35 + r * 2.95
            m.box(x, -2.86, z, 2.7, .16, 2.65, STEEL, M, .07)
            m.box(x, -2.97, z + .14, 2.4, .05, 2.35, col(150, 156, 158), M, .03)
            m.box(x + .85, -3.1, z + 1.1, .28, .24, .7, IRON, M, .06)
            m.box(x - .5, -3.01, z + 1.75, .8, .02, .4, PAPER, P)
    return m


@kit
def drawers_open():
    """one drawer pulled out with somebody on it"""
    m = Mesh(117)
    m.box(0, -1.4, 0, 3.3, 2.8, 3.3, col(40, 44, 46), M, .06)
    m.push(-1.9, -2.9, .3, rz=-104)
    m.box(1.35, 0, 0, 2.7, .16, 2.65, STEEL, M, .07)
    m.pop()
    m.box(0, -5.2, 1.0, 2.4, 6.6, .12, STEEL, M, .03)
    for s in (-1, 1):
        m.box(s * 1.2, -5.2, 1.0, .1, 6.6, .34, STEEL, M, .02)
    m.box(0, -3.2, 1.12, .95, 1.0, .75, LINEN, F, .34)
    m.box(0, -4.9, 1.12, 1.7, 2.2, .8, LINEN, F, .36)
    m.box(0, -6.9, 1.12, 1.3, 2.2, .55, LINEN, F, .25)
    m.box(.3, -8.2, 1.14, .35, .5, .5, col(150, 146, 128), P, .15)
    m.box(-.2, -8.2, 1.14, .35, .5, .5, col(150, 146, 128), P, .15)
    m.box(.35, -8.5, 1.3, .3, .02, .4, PAPER, P)
    return m


@kit
def slab():
    """autopsy table"""
    m = Mesh(118)
    m.box(0, 0, 0, 1.6, 2.2, 2.7, CREAM, "CeramicTiles", .05)
    m.box(0, 0, 2.7, 3.2, 7.6, .26, STEEL, M, .08)
    for s in (-1, 1):
        m.box(s * 1.52, 0, 2.96, .14, 7.6, .18, STEEL, M, .04)
        m.box(0, s * 3.72, 2.96, 3.0, .14, .18, STEEL, M, .04)
    m.cyl(0, -2.9, 2.965, .22, .02, BLACK, P, 12)
    m.tube([(1.1, 3.6, 2.9), (1.1, 3.6, 4.6), (1.1, 2.7, 4.7), (1.1, 2.6, 4.3)], .07, STEEL, M, 7)
    pts = [(-.2 + math.cos(i / 14 * math.tau) * .7 * m.rng.uniform(.5, 1.2), -1 + math.sin(i / 14 * math.tau) * 1.9 * m.rng.uniform(.6, 1.1), 2.975) for i in range(14)]
    m.face(pts, DRIED, P)
    return m


@kit
def sink():
    m = Mesh(119)
    m.box(0, -.9, 2.2, 2.4, 1.7, .18, ENAMEL, "CeramicTiles", .06)
    for x, y, sx, sy in ((-1.12, -.9, .18, 1.7), (1.12, -.9, .18, 1.7), (0, -1.68, 2.4, .16), (0, -.14, 2.4, .22)):
        m.box(x, y, 2.3, sx, sy, .62, ENAMEL, "CeramicTiles", .06)
    m.tube([(0, -.9, 2.2), (0, -.9, 1.4), (0, -.4, 1.2), (0, 0, 1.2)], .11, STEEL, M, 7)
    for x in (-.5, .5):
        m.cyl(x, -.3, 3.3, .13, .1, BRASS, M, 8)
        m.cyl(x, -.3, 2.95, .05, .4, STEEL, M, 6)
    m.tube([(0, -.16, 3.0), (0, -.2, 3.5), (0, -.8, 3.5), (0, -.85, 3.2)], .06, STEEL, M, 7)
    m.box(0, -.06, 4.6, 2.0, .1, 2.4, STEEL, M, .03)
    m.box(0, -.12, 4.72, 1.8, .03, 2.16, col(120, 140, 142), "Glass")
    m.push(.3, -.145, 5.6, ry=38)
    m.box(0, 0, 0, .02, .01, 1.0, col(220, 226, 224), P)
    m.pop()
    return m


@kit
def screen():
    """folding privacy screen, 5.4 wide"""
    m = Mesh(120)
    for i in range(3):
        m.push(-1.8 + i * 1.8, (-.3, .3, -.3)[i] * .6, 0, rz=(16, -16, 16)[i])
        for x in (-.86, .86):
            m.cyl(x, 0, .1, .05, 6.0, ENAMEL, M, 6)
        for z in (.8, 6.0):
            m.cyl(-.86, 0, z, .04, 1.72, ENAMEL, M, 6, axis="x")
        for y, c in ((-.03, LINEN), (.03, tuple(q * .9 for q in LINEN))):
            m.box(0, y, .9, 1.6, .02, 5.0, c, F)
        if i == 1:
            for k in range(5):  # a hand went over it
                m.push(-.3 + k * .14, -.05, 2.6 + (k % 2) * .1, ry=-4 + k * 3)
                m.box(0, 0, 0, .09, .01, 1.5 - abs(k - 2) * .3, BLOOD, P)
                m.pop()
        m.pop()
    return m


@kit
def oxygen():
    m = Mesh(121)
    c = col(52, 84, 74)
    m.lathe(0, 0, [(.52, 0), (.55, .1), (.55, 3.8), (.4, 4.3), (.16, 4.5), (.14, 4.75)], c, M, 14)
    m.lathe(0, 0, [(.56, 3.2), (.57, 3.25), (.57, 3.6), (.56, 3.65)], CREAM, P, 14)
    m.box(0, 0, 4.7, .3, .3, .35, BRASS, M, .05)
    m.cyl(.15, 0, 4.85, .06, .4, BRASS, M, 7, axis="x")
    m.cyl(.6, -.1, 4.88, .22, .12, STEEL, M, 12, axis="y")
    m.tube([(.15, 0, 4.8), (.7, .3, 4.2), (.75, .2, 2.4), (.6, .5, .8), (.9, .9, .05)], .04, BLACK, P, 5)
    return m


@kit
def boiler():
    """the old steam boiler, 13 long along X, 9 high"""
    m = Mesh(122)
    body = col(92, 66, 48)
    for x in (-4.6, 0, 4.6):
        m.box(x, 0, 0, 1.4, 6.2, 2.0, col(104, 82, 66), "Brick", .06)
    m.cyl(-6, 0, 4.7, 3.3, 12, body, M, 30, axis="x")
    for x in (-5.6, -2.8, 0, 2.8, 5.4):
        m.cyl(x, 0, 4.7, 3.42, .34, tuple(q * .8 for q in body), M, 30, axis="x")
    for x in (-6.2, 6.0):
        m.cyl(x, 0, 4.7, 2.9, .24, tuple(q * .72 for q in body), M, 28, axis="x")
    for i in range(12):
        a = i / 12 * math.tau
        m.cyl(-6.34, math.cos(a) * 2.55, 4.7 + math.sin(a) * 2.55, .14, .2, IRON, M, 6, axis="x")
    # furnace door in the long side
    m.box(-2.2, -3.25, 1.9, 3.0, .5, 2.7, IRON, M, .1)
    m.box(-2.2, -3.55, 2.2, 2.3, .16, 2.1, tuple(q * 1.3 for q in IRON), M, .08)
    for i in range(4):
        m.box(-2.2, -3.65, 2.5 + i * .42, 1.7, .05, .16, col(255, 118, 40), "Neon")
    m.box(-1.1, -3.7, 3.0, .2, .3, .5, STEEL, M, .04)
    # gauges, valve stub, pipes
    for i, x in enumerate((.6, 1.9, 3.2)):
        m.cyl(x, -3.5, 5.6, .42, .24, BRASS, M, 16, axis="y")
        m.cyl(x, -3.53, 5.6, .35, .05, CREAM, P, 16, axis="y")
        m.push(x, -3.56, 5.6, ry=-60 + i * 52)
        m.box(0, 0, 0, .05, .02, .3, SIGN, P)
        m.pop()
    m.cyl(4.6, -4.2, 4.2, .3, 1.2, STEEL, M, 12, axis="y")
    m.cyl(4.6, -4.4, 4.2, .12, .3, BRASS, M, 8, axis="y")
    m.tube([(-4, 0, 7.8), (-4, 0, 10.6), (-4, 3.2, 11.2), (-4, 4.6, 11.2)], .5, RUST, M, 12)
    m.tube([(3, 0, 7.8), (3, 0, 11.0), (3, -5, 11.0)], .34, STEEL, M, 10)
    m.tube([(4.6, -3.2, 4.2), (5.6, -3.2, 3.6), (5.8, -3.2, .4), (7.6, -3.0, .4)], .26, RUST, M, 10)
    m.cyl(3, 0, 9.2, .5, .5, BRASS, M, 12)
    return m


@kit
def pump():
    """feeding pump on the wall of the ward: glass cylinder, bellows, lever"""
    m = Mesh(123)
    m.box(0, -.35, 1.4, 3.0, .7, 5.6, SCRUB, M, .1)
    m.box(0, -.72, 1.7, 2.5, .08, 1.1, IRON, M, .03)
    m.cyl(-.65, -1.0, 3.0, .5, 2.9, col(128, 150, 70), "Glass", 16)
    for z in (2.9, 5.85):
        m.cyl(-.65, -1.0, z, .6, .16, BRASS, M, 16)
    for i in range(7):
        m.cyl(.65, -1.0, 3.0 + i * .32, .52 if i % 2 else .4, .32, BLACK, P, 14)
    m.cyl(.65, -1.0, 5.24, .5, .14, STEEL, M, 14)
    m.tube([(.65, -1.0, 5.3), (.65, -1.0, 6.2), (-.65, -1.0, 6.4), (-.65, -1.0, 5.9)], .1, STEEL, M, 8)
    m.tube([(1.1, -.8, 2.2), (1.1, -1.5, 2.6), (1.1, -1.7, 3.3)], .09, RED, M, 7)
    m.lathe(1.1, -1.7, [(.05, 3.2), (.17, 3.3), (.17, 3.55), (.05, 3.65)], RED, P, 9)
    m.tube([(-.65, -1.0, 2.9), (-.8, -1.4, 1.2), (-1.4, -1.6, .2), (-1.1, -2.6, .06), (-2.2, -4.2, .06)], .1, col(120, 124, 78), P, 6)
    m.cyl(.0, -.8, 6.4, .22, .1, col(160, 220, 90), "Neon", 10, axis="y")
    return m


@kit
def ambulance():
    """nose to -Y, original design"""
    m = Mesh(124)
    w, r = col(196, 194, 180), SIGN
    m.push(rz=90)
    m.box(-1.8, 0, 1.3, 11.0, 6.2, 6.6, w, M, .35)
    m.prism([(3.6, 1.3), (8.8, 1.3), (9.0, 2.4), (8.7, 3.6), (6.3, 4.1), (4.9, 6.6), (3.6, 6.7)], -2.9, 2.9, w, M)
    m.prism([(6.15, 4.15), (6.35, 4.2), (4.98, 6.45), (4.8, 6.4)], -2.5, 2.5, col(26, 34, 36), "Glass")
    for s in (-1, 1):
        m.box(4.6, s * 2.93, 3.9, 1.7, .05, 1.9, col(26, 34, 36), "Glass", .02)
        m.box(-1.8, s * 3.13, 3.1, 11.0, .05, .7, r, P)
        for dx in (-.7, .7):  # an H for the house
            m.box(-2.4 + dx, s * 3.14, 4.5, .42, .05, 2.0, r, P)
        m.box(-2.4, s * 3.14, 5.3, 1.4, .05, .42, r, P)
        for x in (-4.6, 6.0):
            m.cyl(x, s * 3.0 - (.8 if s > 0 else 0), 1.3, 1.3, .8, BLACK, P, 18, axis="y")
            m.cyl(x, s * 3.05 - (.04 if s > 0 else 0), 1.3, .65, .06, STEEL, M, 12, axis="y")
        m.box(8.85, s * 2.0, 2.5, .25, .9, .6, col(214, 208, 180), "Glass", .06)
        # back doors stand open
        m.push(-7.3, s * 3.0, 1.6, rz=s * 112)
        m.box(-1.45, 0, 0, 2.9, .2, 6.0, w, M, .05)
        m.box(-1.45, 0, 3.6, 1.7, .24, 1.6, col(26, 34, 36), "Glass", .03)
        m.pop()
    m.box(-7.32, 0, 1.7, .06, 5.4, 5.8, col(18, 20, 22), P)
    m.box(9.0, 0, 1.3, .5, 5.8, .7, STEEL, M, .1)
    m.box(4.2, 0, 6.7, .8, 3.6, .3, BLACK, P, .08)
    for s in (-1.1, 1.1):
        m.box(4.2, s, 6.9, .7, 1.2, .5, col(60, 100, 210), "Glass", .1)
    m.pop()
    return m


@kit
def altar():
    m = Mesh(125)
    stone = col(150, 144, 128)
    m.box(0, 0, 0, 9.4, 4.4, .5, stone, "Marble", .06)
    m.box(0, 0, .5, 6.4, 2.2, 2.7, stone, "Limestone", .1)
    m.box(0, 0, 3.2, 7.2, 2.7, .3, tuple(q * 1.12 for q in stone), "Marble", .08)
    m.box(0, -.4, 3.48, 3.4, 2.3, .05, LINEN, F, .02)
    m.box(0, -1.56, 2.2, 3.4, .04, 1.3, LINEN, F)
    for x in (-2.8, 2.8):
        m.lathe(x, 0, [(.35, 3.5), (.12, 3.7), (.1, 4.6), (.3, 4.8), (.28, 4.86)], BRASS, M, 12)
        m.cyl(x, 0, 4.85, .13, .7, BONE, P, 10)
        m.lathe(x, 0, [(.02, 5.55), (.09, 5.66), (.02, 5.95)], col(255, 190, 90), "Neon", 8)
    return m


@kit
def candles():
    m = Mesh(126)
    for i in range(11):
        a, r = m.rng.uniform(0, math.tau), m.rng.uniform(0, 1.1)
        x, y, h = math.cos(a) * r, math.sin(a) * r * .7, m.rng.uniform(.25, 1.0)
        m.lathe(x, y, [(.2, 0), (.16, .06), (.12, h), (.1, h + .02)], BONE, P, 9)
        if i % 3:
            m.lathe(x, y, [(.015, h + .02), (.07, h + .12), (.012, h + .34)], col(255, 186, 84), "Neon", 6)
    return m


@kit
def stained():
    """tall coloured window lit from behind, 7 wide, 10 high, on the wall"""
    m = Mesh(127)
    lead = col(40, 38, 36)
    m.box(0, -.12, 0, 7.4, .24, .5, col(150, 144, 128), "Limestone", .05)
    pal = (col(150, 44, 40), col(44, 76, 130), col(196, 150, 60), col(60, 116, 92), col(110, 60, 120))
    cols, rows = 6, 9
    for i in range(cols):
        for j in range(rows):
            x0, x1 = -3.3 + i * 1.1, -2.2 + i * 1.1
            z0, z1 = .5 + j, 1.5 + j
            top = 9.5 - abs((x0 + x1) / 2) ** 1.7 * .42
            if z1 > top + .5:
                continue
            d = math.hypot((x0 + x1) / 2, (z0 + z1) / 2 - 5.2)
            c = pal[2] if d < 1.1 else pal[0] if d < 2.2 else pal[(i * 2 + j * 3) % 5]
            k = m.rng.uniform(.5, .82)
            m.face([(x0 + .05, -.1, z0 + .05), (x1 - .05, -.1, z0 + .05), (x1 - .05, -.1, z1 - .05), (x0 + .05, -.1, z1 - .05)], tuple(q * k for q in c), "Neon")
            for a in ((x0, z0, .08, 1.0), (x0, z0, 1.1, .08)):
                m.box(a[0] + a[2] / 2, -.13, a[1], a[2], .16, a[3], lead, M)
    arc = [(3.3 * s, -.2, z) for s, z in ((-1, .3), (-1, 6.4), (-.8, 8.0), (-.45, 9.3), (0, 10), (.45, 9.3), (.8, 8.0), (1, 6.4), (1, .3))]
    m.tube(arc, .26, col(150, 144, 128), "Limestone", 7)
    return m


@kit
def organ():
    """small chapel organ with pipes, 7 wide"""
    m = Mesh(128)
    m.box(0, -1.0, 0, 6.4, 2.0, 3.4, WALNUT, W, .06)
    m.box(0, -2.2, 2.4, 4.6, .9, .2, WALNUT, W, .04)
    for r in range(2):
        m.box(0, -2.35 + r * .35, 2.6 + r * .22, 4.2, .34, .12, BONE, P, .02)
        for i in range(20):
            if i % 7 not in (2, 6):
                m.box(-1.95 + i * .2, -2.25 + r * .35, 2.72 + r * .22, .09, .2, .06, BLACK, P)
    m.box(0, -1.9, 3.4, 3.0, .12, 1.0, OAK, W, .03)
    m.box(0, -.9, 3.4, 6.4, 1.6, .4, OAK, W, .05)
    for i in range(15):
        x = -2.9 + i * .414
        h = 3.2 + abs(i - 7) * .42
        m.lathe(x, -.8, [(.05, 3.8), (.17, 4.3), (.17, 4.3 + h), (.15, 4.32 + h)], STEEL if i % 5 else BRASS, M, 9)
        m.box(x, -.98, 4.45, .16, .03, .16, BLACK, P)
    m.box(0, -3.6, 1.5, 3.4, 1.0, .18, WALNUT, W, .04)
    for x in (-1.5, 1.5):
        m.box(x, -3.6, 0, .16, .8, 1.5, WALNUT, W)
    return m


@kit
def recorder_reel():
    """big two-reel tape machine on a cart: the master tape"""
    m = Mesh(129)
    m.box(0, 0, 0, 3.2, 1.8, 2.4, IRON, M, .06)
    m.push(0, -.1, 2.4, rx=18)
    m.box(0, 0, 0, 3.4, 1.0, 3.0, col(120, 112, 92), M, .08)
    for x in (-.8, .8):
        m.cyl(x, -.62, 2.0, .7, .1, col(60, 44, 34), P, 22, axis="y")
        m.cyl(x, -.66, 2.0, .2, .08, STEEL, M, 12, axis="y")
        for i in range(3):
            a = i / 3 * math.tau + x
            m.box(x + math.cos(a) * .42, -.66, 1.93 + math.sin(a) * .42, .16, .03, .16, BONE, P, .04)
    m.tube([(-.8, -.6, 1.3), (-.3, -.6, .9), (.3, -.6, .9), (.8, -.6, 1.3)], .03, col(60, 44, 34), P, 4)
    m.box(0, -.6, .72, .7, .2, .34, STEEL, M, .04)
    for i in range(5):
        m.box(-1.1 + i * .3, -.55, .25, .2, .14, .2, (RED, CREAM, CREAM, CREAM, col(80, 110, 80))[i], P, .03)
    m.box(1.0, -.53, .25, .7, .06, .5, col(230, 214, 150), "Neon")
    m.pop()
    return m


@kit
def statue():
    """hooded stone figure with covered face, 9 high"""
    m = Mesh(130)
    s = col(134, 134, 124)
    m.box(0, 0, 0, 4.4, 4.4, .7, s, "Limestone", .1)
    m.box(0, 0, .7, 3.2, 3.2, 2.2, s, "Limestone", .1)
    m.lathe(0, 0, [(1.35, 2.9), (1.2, 3.6), (1.0, 5.4), (1.05, 6.8), (.95, 7.5), (.5, 8.0)], s, "Limestone", 16)
    m.lathe(0, -.1, [(.45, 7.7), (.68, 8.1), (.72, 8.7), (.5, 9.2), (.08, 9.45)], s, "Limestone", 14)
    for i in range(10):
        a = i / 10 * math.tau
        m.tube([(math.cos(a) * 1.3, math.sin(a) * 1.3, 2.95), (math.cos(a + .1) * 1.03, math.sin(a + .1) * 1.03, 5.4), (math.cos(a + .1) * .98, math.sin(a + .1) * .98, 7.3)], .13, tuple(q * .92 for q in s), "Limestone", 5)
    for x in (-1, 1):  # hands before the face
        m.tube([(x * 1.0, -.1, 7.2), (x * 1.15, -.9, 6.8), (x * .3, -.95, 8.2)], .24, s, "Limestone", 8)
        m.box(x * .24, -.86, 8.1, .42, .24, .72, s, "Limestone", .1)
    return m


@kit
def tree_dead():
    m = Mesh(131)
    bark = col(62, 54, 48)

    def branch(p, d, l, r, k):
        q = [p]
        for _ in range(3):
            d = tuple(a + m.rng.uniform(-.24, .24) for a in d)
            n = math.sqrt(sum(a * a for a in d))
            q.append(tuple(a + b / n * l / 3 for a, b in zip(q[-1], d)))
        m.tube(q, r, bark, W, 6 if r > .2 else 4)
        if k:
            for _ in range(3 if k > 1 else 2):
                b = q[m.rng.randrange(1, 4)]
                branch(b, (m.rng.uniform(-1, 1), m.rng.uniform(-1, 1), m.rng.uniform(.2, 1)), l * .62, r * .5, k - 1)
    branch((0, 0, 0), (.05, 0, 1), 11, .62, 3)
    for a in range(5):
        t = a / 5 * math.tau
        m.tube([(0, 0, .8), (math.cos(t) * 1.0, math.sin(t) * 1.0, .2), (math.cos(t) * 2.0, math.sin(t) * 2.0, -.1)], .24, bark, W, 5)
    return m


@kit
def door_ward():
    """swing leaf with a round window and a kick plate, 4.6 wide, hinge at the origin"""
    m = Mesh(132)
    w, h, t = 4.6, 8.4, .26
    c = col(146, 162, 144)
    m.box(w / 2, 0, 0, w, t, h, c, W, .04)
    for s in (-1, 1):
        m.push(w / 2 + .2, s * .14, 5.9, rx=90)
        m.cyl(0, 0, -.05, .95, .1, STEEL, M, 22)
        m.cyl(0, 0, -.08, .76, .16, col(108, 130, 124), "Glass", 22)
        m.pop()
        m.box(w / 2, s * .15, .15, w - .4, .04, 1.7, STEEL, M, .02)
        m.box(w - .45, s * .2, 3.2, .3, .12, 1.7, STEEL, M, .05)
        for i in range(3):
            m.push(1.5 + i * .4, s * .15, 3.4 + i * .1, ry=6)
            m.box(0, 0, 0, .1, .01, 1.0 - i * .2, DRIED, P)
            m.pop()
    return m


@kit
def column_round():
    """slim iron ward column, 12 high"""
    m = Mesh(133)
    m.lathe(0, 0, [(.75, 0), (.75, .3), (.5, .6), (.34, .9), (.3, 10.6), (.5, 11.0), (.8, 11.5), (.8, 12)], ENAMEL, M, 14)
    return m


@kit
def ward_desk():
    """night nurse's desk: lamp with a green shade, book, bell"""
    m = Mesh(134)
    m.box(0, 0, 2.7, 5.2, 2.5, .18, WALNUT, W, .06)
    for x in (-2.1, 2.1):
        m.box(x, 0, 0, .9, 2.2, 2.7, OAK, W, .05)
    m.box(0, .9, .8, 3.4, .1, 1.9, OAK, W)
    m.lathe(-1.7, .4, [(.4, 2.88), (.34, 2.98), (.07, 3.05), (.06, 4.1)], BRASS, M, 12)
    m.lathe(-1.7, .4, [(.75, 4.0), (.72, 4.08), (.36, 4.55), (.1, 4.6)], col(46, 104, 74), "Glass", 14)
    m.cyl(-1.7, .4, 3.95, .55, .04, col(255, 226, 150), "Neon", 14)
    m.box(.3, -.2, 2.88, 1.5, 1.1, .16, col(96, 40, 34), F, .03)
    m.box(-.07, -.2, 3.04, .7, 1.0, .03, PAPER, P)
    m.box(.67, -.2, 3.04, .7, 1.0, .03, PAPER, P)
    m.lathe(1.9, -.4, [(.3, 2.88), (.28, 3.0), (.2, 3.18), (.03, 3.24)], BRASS, M, 12)
    return m


# things to take -------------------------------------------------------------------------------------------------------
@kit
def item_valve():
    """red valve wheel"""
    m = Mesh(140)
    ring = [(math.cos(i / 18 * math.tau) * .55, math.sin(i / 18 * math.tau) * .55, .14) for i in range(19)]
    m.tube(ring, .08, RED, M, 7)
    for i in range(4):
        a = i / 4 * math.tau + .4
        m.tube([(0, 0, .14), (math.cos(a) * .52, math.sin(a) * .52, .14)], .05, RED, M, 6)
    m.cyl(0, 0, .02, .16, .26, BRASS, M, 10)
    return m


@kit
def item_tape():
    """a reel of tape in an open box"""
    m = Mesh(141)
    m.box(0, 0, 0, 1.3, 1.3, .06, col(120, 92, 60), P, .02)
    m.cyl(0, 0, .07, .52, .1, col(60, 44, 34), P, 20)
    m.cyl(0, 0, .06, .16, .14, STEEL, M, 12)
    m.box(.3, -.5, .065, .5, .2, .01, PAPER, P)
    return m


@kit
def item_wardkey():
    m = Mesh(142)
    ring = [(math.cos(i / 14 * math.tau) * .2, math.sin(i / 14 * math.tau) * .2, .06) for i in range(15)]
    m.tube(ring, .03, BRASS, M)
    m.cyl(.2, 0, .06, .045, .75, BRASS, M, 8, axis="x")
    m.box(.86, -.12, .03, .1, .2, .06, BRASS, M)
    m.box(.72, -.1, .03, .07, .16, .06, BRASS, M)
    m.box(-.4, .02, .01, .4, .5, .04, col(150, 162, 140), P, .02)
    return m


@kit
def item_rifle():
    """fictional short carbine on its side, 3.2 long"""
    m = Mesh(143)
    m.box(0, 0, .03, 1.2, .3, .2, IRON, M, .04)
    m.cyl(.55, .06, .13, .05, 1.3, IRON, M, 10, axis="x")
    m.box(.95, .0, .03, .9, .24, .2, col(70, 74, 62), P, .05)
    m.push(-.55, 0, .03, rz=6)
    m.box(-.6, -.06, 0, 1.1, .3, .18, col(70, 74, 62), P, .05)
    m.pop()
    m.push(.05, -.35, .04, rz=12)
    m.box(0, 0, 0, .22, .6, .16, BLACK, M, .03)
    m.pop()
    m.push(-.42, -.28, .04, rz=-14)
    m.box(0, 0, 0, .2, .42, .16, col(70, 74, 62), P, .04)
    m.pop()
    m.box(.0, .22, .06, .5, .1, .14, BLACK, M, .03)
    return m


# worn by the Matron ---------------------------------------------------------------------------------------------------
@kit
def matron_drip():
    """frame on the back with bottles and hoses; the back looks to -Y; origin = between the shoulders"""
    m = Mesh(151)
    for x in (-.8, .8):
        m.tube([(x, .2, -1.6), (x, -.3, -1.4), (x, -.35, 1.6), (x * 1.3, -.3, 2.9)], .07, STEEL, M, 6)
    for z in (-1.2, 0, 1.4):
        m.cyl(-.8, -.35, z, .05, 1.6, STEEL, M, 6, axis="x")
    m.tube([(-1.04, -.3, 2.9), (0, -.35, 3.15), (1.04, -.3, 2.9)], .06, STEEL, M, 6)
    for i, x in enumerate((-.75, 0, .75)):
        c = (col(150, 176, 80), col(110, 24, 20), col(150, 176, 80))[i]
        m.cyl(x, -.6, 1.5, .28, 1.1, c, "Glass", 12)
        m.cyl(x, -.6, 1.38, .16, .14, BRASS, M, 9)
        m.tube([(x, -.6, 1.4), (x * 1.6, -.7, .5), (x * 1.8, -.2, -.3), (x * 1.2, .5, -.2)], .05, c, P, 5)
    m.box(0, -.7, -1.0, 1.5, .5, 1.7, SCRUB, M, .1)
    m.cyl(-.3, -1.0, -.1, .24, .08, col(170, 230, 100), "Neon", 12, axis="y")
    for s in (-1, 1):  # hoses that drag behind
        m.tube([(s * .5, -.9, -1.0), (s * .9, -1.6, -2.0), (s * .7, -2.4, -3.0), (s * 1.2, -3.6, -3.25)], .08, col(120, 124, 78), P, 5)
    return m
