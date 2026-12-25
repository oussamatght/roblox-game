"""The Cantor, boss of the radio station, and Jonas Reke, the sixth of Echo (chapter 3). Original figures. The Cantor is hung in
four pieces on the limbs of his rig like the Matron: origin in the middle of the limb, front = +Y."""
import math
from meshlib import Mesh, col
from kit_station import kit, W, M, P, BRASS, IRON, STEEL, BLACK
from kit_matron import surf, limb, lerp, mix, nz

SKIN, ROT, TAPE, TAPE2 = col(146, 142, 130), col(70, 40, 32), col(46, 32, 27), col(92, 62, 44)
COPPER, GLOW, HOT, GLASS = col(176, 100, 58), col(255, 140, 50), col(255, 200, 130), col(120, 140, 138)
SHIRT = col(118, 114, 100)

CHEST = [(-1.2, .72, .5), (-.6, .62, .44), (0, .78, .56), (.7, 1.02, .62), (1.1, 1.0, .5), (1.4, .62, .36), (1.6, .28, .26), (2.1, .22, .22)]


def ribbon(m, pts, w, c, twist=0.0, a0=0.0):
    """a strip of tape through the points, seen from both sides"""
    from mathutils import Vector
    pts = [Vector(p) for p in pts]
    rows = []
    for i, p in enumerate(pts):
        a = a0 + twist * i
        s = Vector((math.cos(a), math.sin(a), 0)) * w / 2
        rows.append((p - s, p + s))
    for i in range(len(rows) - 1):
        (a, b), (d, e) = rows[i], rows[i + 1]
        k = 1.1 - .5 * i / len(rows)
        m.face([a, b, e, d], tuple(q * k for q in c), P, True)
        m.face([d, e, b, a], tuple(q * k * .7 for q in c), P, True)


@kit
def cantor_body():
    """an open chest full of glowing valves over a long skirt of magnetic tape"""
    m = Mesh(260)

    def trunk(a, t):
        z = -1.2 + t * 3.3
        rx, ry = lerp(CHEST, z)
        x, y = math.cos(a) * rx, math.sin(a) * ry
        if y > 0:  # the chest is hollow
            k = math.exp(-((x / .52) ** 2 + ((z - .35) / .72) ** 2) ** 2)
            y -= k * (.62 * ry + .28)
        return (x, y, z)

    def tint(p, a, t):
        c = mix(SHIRT, ROT, nz(p, 1.6) * .9 + .25)
        if math.sin(a) > 0:
            k = math.exp(-((p[0] / .56) ** 2 + ((p[2] - .35) / .76) ** 2) ** 2)
            c = mix(c, col(46, 12, 8), k * 1.5)
        if p[2] > 1.42:
            c = mix(SKIN, ROT, nz(p, 3) + .1)
        return c
    surf(m, trunk, 64, 44, tint)
    # three valves where the heart was
    for x, z, s in ((-.24, -.12, .62), (.22, .02, .7), (-.03, .55, .5)):
        m.cyl(x, .1, z, .2 * s, .16, COPPER, M, 12)
        m.cyl(x, .1, z + .16, .11 * s, .62 * s, GLOW, "Neon", 10)
        m.lathe(x, .1, [(.17 * s, z + .16), (.23 * s, z + .3 * s), (.23 * s, z + .75 * s), (.13 * s, z + 1.0 * s), (.03 * s, z + 1.16 * s)], GLASS, "Glass", 14)
    for i in range(4):  # ribs grown over with copper
        z = -.32 + i * .36
        for s in (-1, 1):
            m.tube([(s * .72, .22, z + .14), (s * .6, .46, z + .08), (s * .36, .58, z - .02), (s * .15, .55, z - .1)], .055, mix(SKIN, COPPER, .25 + .2 * (i % 2)), P, 7)
    for i in range(7):  # windings round neck and shoulders
        z = 1.44 + i * .075
        rx, ry = lerp(CHEST, z)
        m.tube([(math.cos(k / 20 * math.tau) * (rx + .03), math.sin(k / 20 * math.tau) * (ry + .03), z) for k in range(21)], .03, COPPER, M, 5)
    for s in (-1, 1):
        for i in range(5):
            a = .5 + i * .16
            m.tube([(s * (.5 + .1 * i), .42 - i * .02, 1.28 - i * .02), (s * (.62 + .1 * i), 0, 1.44 - i * .06), (s * (.5 + .1 * i), -.42, 1.2 - i * .02)], .03, COPPER, M, 5)
        m.tube([(s * .3, -.3, 1.5), (s * .9, -.8, 2.1), (s * 1.1, -1.0, 3.0), (s * .9, -.95, 3.9)], .035, STEEL, M, 6)  # aerials
        m.lathe(s * .9, -.95, [(.02, 3.84), (.09, 3.9), (.09, 4.0), (.02, 4.06)], col(255, 46, 34), "Neon", 9)
    # a reel on the back still turns out tape
    m.push(0, -.62, .4, rx=90)
    m.cyl(0, 0, .02, .72, .14, TAPE, P, 26)
    for z in (0, .18):
        for i in range(3):
            m.push(rz=i * 120)
            m.box(.42, 0, z, .68, .4, .025, STEEL, M)
            m.pop()
    m.cyl(0, 0, -.02, .2, .26, STEEL, M, 12)
    m.pop()
    # skirt: strips of tape down to the floor, an inner cloth so that no legs show
    surf(m, lambda a, t: (math.cos(a) * (.62 + (1 - t) * .72), math.sin(a) * (.46 + (1 - t) * .76), -3.95 + t * 3.1), 30, 8, lambda p, a, t: tuple(q * (.5 + .25 * math.sin(a * 15)) for q in TAPE))
    r = m.rng
    for ring, n, out in ((0, 40, .06), (1, 34, .16)):
        for i in range(n):
            a = (i + r.uniform(-.3, .3)) / n * math.tau
            z0, z1 = -.75 - .12 * ring + r.uniform(-.1, .1), -3.92 + r.random() ** 2 * 1.5
            pts, k = [], 9
            for j in range(k):
                t = j / (k - 1)
                rad = .6 + out + t * (.78 + r.uniform(-.03, .08))
                b = a + math.sin(t * 5 + i) * .05
                pts.append((math.cos(b) * rad, math.sin(b) * rad * (.76 + t * .16), z0 + (z1 - z0) * t))
            ribbon(m, pts, r.uniform(.13, .24), TAPE if r.random() < .62 else TAPE2, r.uniform(-.09, .09), a + math.pi / 2)
    for i in range(4):  # belt of cable
        z = -.92 + i * .08
        m.tube([(math.cos(k / 24 * math.tau) * .72, math.sin(k / 24 * math.tau) * .54, z + .02 * math.sin(k * 2.1 + i)) for k in range(25)], .05, BLACK if i % 2 else COPPER, P if i % 2 else M, 6)
    return m


def cantor_arm(s):
    """bare arm wound with tape; the fingers are the plugs of a switchboard"""
    m = Mesh(262 + s)
    x = -s * .92

    def flesh(p, a, t):
        c = mix(SKIN, ROT, nz(p, 2.4) * .9 + .15 + max(0, t - .7) * .8)
        if .08 < t < .3 or .55 < t < .8:
            return tuple(q * (.75 + .3 * (math.sin(p[2] * 24 + a) > 0)) for q in TAPE2)
        return c
    hand = (x + s * .3, .7, -2.6)
    limb(m, [(x + s * .02, 0, 1.15), (x + s * .14, -.05, .2), (x + s * .26, -.1, -.8), (x + s * .3, .3, -1.8), hand], [.32, .27, .21, .19, .13], flesh, 16, 7)
    m.lathe(x + s * .02, 0, [(.31, .9), (.34, 1.08), (.3, 1.26), (.18, 1.38), (.04, 1.42)], mix(SKIN, ROT, .3), P, 18)
    for i in range(6):
        z = .75 - i * .2
        m.tube([(x + s * .1 + math.cos(k / 12 * math.tau) * .3, -.03 + math.sin(k / 12 * math.tau) * .3, z + k * .012) for k in range(13)], .022, COPPER, M, 4)
    m.push(hand[0], hand[1], hand[2], rx=18)
    m.box(0, 0, -.5, .24, .52, .6, mix(SKIN, ROT, .4), P, .08, taper=.7)
    for i in range(5):
        y = -.22 + i * .11
        pts = [(0, .24, -.12), (0, .48, -.34), (0, .56, -.66)] if i == 4 else [(0, y, -.46), (s * .07, y * 1.5, -.92), (-s * .02, y * 1.9, -1.3 - .1 * (i in (1, 2)))]
        m.tube(pts, .058, mix(SKIN, ROT, .5), P, 7)
        q = pts[-1]
        m.cyl(q[0], q[1], q[2] - .22, .085, .26, BLACK, P, 10)
        m.cyl(q[0], q[1], q[2] - .58, .045, .36, BRASS, M, 9)
        m.lathe(q[0], q[1], [(.004, q[2] - .74), (.05, q[2] - .66), (.045, q[2] - .58)], BRASS, M, 9)
    m.pop()
    m.tube([(hand[0], hand[1] - .1, hand[2] + .1), (hand[0] + s * .3, hand[1] - .5, hand[2] - .5), (hand[0] + s * .2, hand[1] - .7, hand[2] - 1.2)], .04, BLACK, P, 6)
    return m


@kit
def cantor_arm_r():
    return cantor_arm(1)


@kit
def cantor_arm_l():
    return cantor_arm(-1)


@kit
def cantor_head():
    """a singer's open mouth under a studio microphone that has taken the place of eyes and brow"""
    m = Mesh(266)

    def skull(a, t):
        h = math.pi * (t - .5)
        x, y, z = math.cos(a) * math.cos(h), math.sin(a) * math.cos(h), math.sin(h)
        jaw = 1 - max(0, -z) * .34
        px, py, pz = x * .56 * jaw, y * .62, z * 1.0 - max(0, -z) * .18
        if y > 0:
            k = math.exp(-(((px) / .23) ** 2 + ((pz + .52) / .34) ** 2) ** 2)  # the mouth stands wide open
            py -= k * .5
            py += .05 * math.exp(-((math.hypot(px / .3, (pz + .52) / .42) - 1) / .16) ** 2)
            py -= (math.exp(-((abs(px) - .4) / .1) ** 2 - ((pz + .3) / .3) ** 2)) * .1
        return (px, py, pz)

    def tint(p, a, t):
        c = mix(SKIN, ROT, nz(p, 3) * .8 + .15)
        if p[1] > -.1:
            c = mix(c, col(30, 6, 6), 1.5 * math.exp(-((p[0] / .24) ** 2 + ((p[2] + .52) / .35) ** 2) ** 2) * (math.sin(a) > .2))
        return c
    surf(m, skull, 52, 40, tint)
    m.cyl(0, .06, -.62, .09, .16, GLOW, "Neon", 10)  # light from the throat
    for i in range(7):  # teeth
        x = -.17 + i * .057
        m.box(x, .47 - abs(x) * .3, -.3, .045, .05, .09, col(196, 186, 150), P, .01)
        m.box(x * .85, .43 - abs(x) * .3, -.84, .042, .05, .08, col(196, 186, 150), P, .01)
    # the microphone head: grille of rings and bars
    m.push(0, .06, .02, rx=-6)
    prof = [(.6, 0), (.69, .08), (.69, .62), (.62, .84), (.4, 1.02), (.06, 1.1)]
    m.lathe(0, 0, [(r * .95, z) for r, z in prof], BLACK, M, 26)
    m.lathe(0, 0, [(.66, -.1), (.74, -.06), (.74, .06), (.68, .1)], STEEL, M, 28)
    m.lathe(0, 0, [(.7, .56), (.735, .6), (.735, .66), (.69, .7)], STEEL, M, 28)
    for i in range(24):
        a = i / 24 * math.tau
        m.tube([(math.cos(a) * r, math.sin(a) * r, z) for r, z in prof], .02, STEEL, M, 4)
    for z, r in ((.2, .7), (.32, .7), (.44, .7), (.8, .65), (.94, .52)):
        m.tube([(math.cos(k / 26 * math.tau) * r, math.sin(k / 26 * math.tau) * r, z) for k in range(27)], .016, STEEL, M, 4)
    for s in (-1, 1):  # something looks out between the bars
        m.lathe(s * .24, .58, [(.01, .26), (.06, .29), (.075, .34), (.06, .39), (.01, .42)], HOT, "Neon", 9)
    m.pop()
    for s in (-1, 1):  # screws through the bone
        m.cyl(s * .5 - (.24 if s < 0 else 0), -.02, -.06, .07, .24, IRON, M, 9, axis="x")
        m.tube([(s * .4, -.3, .1), (s * .7, -.6, -.3), (s * .5, -.6, -.9), (s * .25, -.4, -1.3)], .05, BLACK, P, 6)
    return m


@kit
def jonas():
    """Jonas Reke: a soldier in an open field jacket, headphones on, a bandaged throat, one hand on them. Stands on the floor, looks to +Y"""
    m = Mesh(268)
    JACKET, SHIRT2, FACE, HAIR, WOOL = col(74, 82, 60), col(120, 116, 100), col(176, 134, 108), col(66, 50, 38), col(62, 74, 88)
    for s in (-1, 1):
        limb(m, [(s * .3, 0, 2.35), (s * .33, .06, 1.35), (s * .35, 0, .3)], [.32, .25, .21], lambda p, a, t: mix(col(68, 70, 58), ROT, nz(p, 2) * .5), 13, 5)
        m.box(s * .36, .16, 0, .38, .92, .34, col(34, 28, 24), P, .12)
        m.box(s * .52, .02, 1.5, .14, .4, .5, col(62, 64, 52), P, .05)
    prof = [(2.0, .6, .42), (2.6, .62, .44), (3.3, .74, .5), (3.85, .8, .46), (4.12, .55, .36), (4.3, .25, .25)]
    surf(m, lambda a, t: (math.cos(a) * lerp(prof, 2.05 + t * 2.2)[0] * .94, math.sin(a) * lerp(prof, 2.05 + t * 2.2)[1] * .94, 2.05 + t * 2.2), 34, 14, lambda p, a, t: mix(SHIRT2, ROT, nz(p, 2) * .5))

    def coat(a, t):
        z = 1.85 + t * 2.4
        rx, ry = lerp(prof, z)
        o = .05 + .05 * (1 - t)
        return (math.cos(a) * (rx + o), math.sin(a) * (ry + o), z)
    surf(m, coat, 36, 18, lambda p, a, t: mix(JACKET, BLACK, nz(p, 1.8) * .55 + .05), closed=False, a0=108, a1=432, back=True)
    for s in (-1, 1):
        m.box(s * .42, .5, 3.2, .36, .1, .36, tuple(q * .88 for q in JACKET), P, .04)
        m.box(s * .46, .5, 2.1, .4, .1, .44, tuple(q * .88 for q in JACKET), P, .04)
        m.tube([(s * .24, .5, 2.0), (s * .26, .53, 3.0), (s * .3, .46, 3.9), (s * .22, .26, 4.28)], .06, tuple(q * .8 for q in JACKET), P, 6)
    m.box(.42, .565, 3.36, .2, .02, .08, BRASS, M)
    surf(m, lambda a, t: (math.cos(a) * .66, math.sin(a) * .47, 2.02 + t * .16), 30, 1, lambda p, a, t: col(46, 38, 28))
    m.lathe(0, .04, [(.27, 4.05), (.24, 4.3), (.23, 4.62)], FACE, P, 14)
    surf(m, lambda a, t: (math.cos(a) * (.275 + .02 * math.sin(t * 16)), math.sin(a) * (.275 + .02 * math.sin(t * 16)) + .04, 4.14 + t * .34), 24, 7,
         lambda p, a, t: mix(col(190, 180, 154), col(110, 24, 18), 1.0 - math.hypot(p[0], (p[2] - 4.32) * 1.4) / .22 if p[1] > 0 else nz(p, 3) * .4))
    sleeve = lambda p, a, t: mix(JACKET, BLACK, nz(p, 2) * .5 + .05)
    limb(m, [(-.68, 0, 3.85), (-.94, -.02, 3.15), (-.96, .08, 2.55), (-.9, .22, 2.05)], [.26, .23, .2, .17], sleeve, 14, 6)
    limb(m, [(.68, 0, 3.85), (1.06, .16, 3.3), (1.0, .5, 3.55), (.62, .32, 4.5)], [.26, .23, .2, .15], sleeve, 14, 7)  # hand at the headphones
    for x, y, z in ((-.89, .26, 1.84), (.55, .22, 4.68)):
        m.lathe(x, y, [(.04, z - .18), (.13, z - .1), (.15, z), (.12, z + .12), (.03, z + .18)], FACE, P, 11)
    # head
    m.push(0, .06, 4.84, rx=8, ry=3)

    def face(a, t):
        h = math.pi * (t - .5)
        x, y, z = math.cos(a) * math.cos(h), math.sin(a) * math.cos(h), math.sin(h)
        px, py, pz = x * .41 * (1 - max(0, -z) * .24), y * .45, z * .56
        if y > 0:
            g = lambda cx, cz, r: math.exp(-(((px - cx) ** 2 + (pz - cz) ** 2) / r ** 2))
            py -= (g(.15, .07, .09) + g(-.15, .07, .09)) * .06 + (g(.25, -.2, .12) + g(-.25, -.2, .12)) * .05
            py += g(0, -.08, .07) * .12 + g(0, .02, .05) * .05 + g(0, -.45, .13) * .05 + math.exp(-((pz - .17) / .045) ** 2) * .035 * (abs(px) < .3)
        return (px, py, pz)

    def tint(p, a, t):
        c = mix(FACE, col(120, 80, 66), nz(p, 5) * .6)
        if p[1] > 0:
            for s in (-1, 1):
                c = mix(c, col(84, 56, 50), 1.15 - math.hypot(p[0] - s * .15, p[2] - .06) / .1)
            if p[2] < -.18:  # nine days without a razor
                c = mix(c, HAIR, .55 - abs(p[2] + .36) * 1.1 + nz(p, 9) * .5)
        return c
    surf(m, face, 40, 30, tint)
    surf(m, lambda a, t: (math.cos(a) * (.435 - .1 * t * t) * (1 + .03 * math.cos(a * 9)), math.sin(a) * (.47 - .1 * t * t) - .03, .2 + t * .36 + .06 * math.sin(a) * (1 - t)), 34, 6, lambda p, a, t: tuple(q * (.8 + .22 * math.cos(a * 34)) for q in WOOL))
    surf(m, lambda a, t: (math.cos(a) * (.445 + .035 * math.sin(t * math.pi)), math.sin(a) * (.48 + .035 * math.sin(t * math.pi)) - .03, .17 + t * .15 + .06 * math.sin(a)), 34, 4, lambda p, a, t: tuple(q * (.62 + .2 * math.cos(a * 34)) for q in WOOL))
    m.lathe(0, -.03, [(.34, .54), (.24, .6), (.05, .63)], WOOL, P, 24)
    surf(m, lambda a, t: (math.cos(a) * .43, math.sin(a) * .46 - .02, -.2 + t * .44), 20, 4, lambda p, a, t: mix(HAIR, BLACK, nz(p, 6) * .8 + .2), closed=False, a0=196, a1=344)
    for s in (-1, 1):
        m.lathe(s * .15, .335, [(.01, .02), (.045, .035), (.055, .07), (.045, .105), (.01, .12)], col(224, 216, 204), P, 10)
        m.lathe(s * .15, .34, [(.062, .074), (.062, .088), (.05, .118), (.01, .134)], mix(FACE, col(110, 70, 60), .4), P, 10)
        m.cyl(s * .15, .385, .055, .022, .012, col(60, 70, 62), P, 9, axis="y")
        m.tube([(s * .06, .44, .17), (s * .15, .45, .19), (s * .25, .38, .14)], .028, HAIR, P, 6)
        m.cyl(s * .4 - (.0 if s > 0 else .16), .0, .0, .2, .16, BLACK, P, 18, axis="x")  # headphones
        m.cyl(s * .54 - (.0 if s > 0 else .04), .0, .0, .14, .04, STEEL, M, 16, axis="x")
    m.tube([(math.cos(k / 14 * math.pi) * .5, -.02, .06 + math.sin(k / 14 * math.pi) * .62) for k in range(15)], .045, BLACK, P, 7)
    m.tube([(-.1, .41, -.315), (-.04, .428, -.298), (0, .43, -.303), (.04, .428, -.298), (.1, .41, -.315)], .009, col(110, 66, 58), P, 5)
    m.pop()
    m.tube([(-.5, 0, 4.7), (-.62, .3, 4.0), (-.4, .55, 3.0), (-.7, .6, 1.6), (-.5, 1.0, .1), (-.3, 2.2, .06)], .03, BLACK, P, 6)
    return m
