"""The Matron, boss of the night ward (chapter 2): an original figure in four pieces that ChapterService hangs on the limbs of
her rig. Every piece has its origin in the middle of the limb it belongs to and looks to +Y (the front in Roblox)."""
import math
from mathutils import noise, Vector
from meshlib import Mesh, col
from kit_station import kit, W, M, P, BRASS, IRON, STEEL, BLACK

DRESS, APRON, SKIN, GAUZE = col(84, 104, 112), col(196, 190, 168), col(150, 156, 136), col(182, 172, 142)
BLOOD, OLD, HAIR = col(84, 12, 10), col(66, 34, 24), col(46, 42, 40)


def mix(a, b, k):
    k = max(0, min(1, k))
    return tuple(x * (1 - k) + y * k for x, y in zip(a, b))


def nz(p, f, s=0):
    return noise.noise(Vector((p[0] * f + s, p[1] * f, p[2] * f + s * .7)))


def surf(m, fn, na, nt, colour, mat=P, closed=True, a0=0, a1=360, back=False):
    """smooth skin fn(angle, 0..1) -> point; colour(point, angle, t) per corner"""
    k = na if closed else na + 1
    pts = [[Vector(fn(math.radians(a0 + (a1 - a0) * i / na), j / nt)) for i in range(k)] for j in range(nt + 1)]
    ids = [[m.vert(p) for p in r] for r in pts]
    cs = [[colour(p, math.radians(a0 + (a1 - a0) * i / na), j / nt) for i, p in enumerate(r)] for j, r in enumerate(pts)]
    for j in range(nt):
        for i in range(na):
            h = (i + 1) % k
            q = [(j, i), (j, h), (j + 1, h), (j + 1, i)]
            m.f.append(([ids[y][x] for y, x in q], [cs[y][x] for y, x in q], mat, True))
            if back:
                q.reverse()
                m.f.append(([m.vert(pts[y][x] * .995) for y, x in q], [mix(cs[y][x], BLACK, .5) for y, x in q], mat, True))


def lerp(tab, z):
    for a, b in zip(tab, tab[1:]):
        if z <= b[0]:
            k = (z - a[0]) / (b[0] - a[0])
            k = k * k * (3 - 2 * k)
            return tuple(p + (q - p) * k for p, q in zip(a[1:], b[1:]))
    return tab[-1][1:]


BODY = [(-3.9, 1.95, 1.9), (-3.0, 1.62, 1.6), (-1.6, 1.12, 1.08), (-.5, .74, .6), (-.15, .7, .55), (.6, .92, .68), (1.05, 1.06, .56), (1.35, .8, .44), (1.55, .36, .34), (2.0, .27, .28)]


def body_at(a, z, out=0):
    rx, ry = lerp(BODY, z)
    fold = max(0, min(1, (-.5 - z) / 2.6))
    w = 1 + fold * (.075 * math.cos(a * 9 + .6 * math.sin(z)) + .04 * math.cos(a * 16 + 1.3))
    return (math.cos(a) * (rx * w + out), math.sin(a) * (ry * w + out) + max(0, z - 1) * .18, z)


@kit
def matron_body():
    """a floor-long uniform with an apron; she is thin and far too tall"""
    m = Mesh(160)

    def dress(a, t):
        z = -3.9 + t * 5.45
        p = body_at(a, z)
        return (p[0], p[1], z + (nz((math.cos(a) * 3, math.sin(a) * 3, 0), 1.3) * .5 if t == 0 else 0))

    def tint(p, a, t):
        c = mix(OLD, DRESS, .25 + (p[2] + 3.9) / 1.9 + nz(p, 1.4) * .5)
        k = .84 + .22 * math.cos(a * 9 + .6 * math.sin(p[2])) * max(0, min(1, (-.5 - p[2]) / 2))
        return tuple(q * k for q in c)
    surf(m, dress, 72, 34, tint)
    # neck, with the marks of the hoses
    surf(m, lambda a, t: body_at(a, 1.5 + t * .6), 18, 4, lambda p, a, t: mix(SKIN, BLOOD, .35 + nz(p, 3)))
    # apron: bib and skirt, stiff with what ran down it

    def blood(p, a, t):
        d = math.hypot(p[0] * 1.1 - .1, (p[2] + .6) * .55)
        run = nz((p[0] * 3.2, 0, p[2] * .35), 1.6, 4)
        c = mix(APRON, BLOOD, (.62 - d) * 1.6 + run * 1.1)
        return mix(c, OLD, max(0, -2.4 - p[2]) * .6 + nz(p, 1.1, 9) * .35)

    def skirt(a, t):
        z = -3.45 + t * 3.3
        rx, ry = lerp(BODY, z)  # lies on top of the folds of the dress
        k = 1.02 + .115 * max(0, min(1, (-.5 - z) / 2.6)) + .012 * math.cos(a * 12)
        return (math.cos(a) * (rx * k + .05), math.sin(a) * (ry * k + .05), z)
    surf(m, skirt, 40, 30, blood, closed=False, a0=26, a1=154, back=True)
    surf(m, lambda a, t: body_at(a, -.15 + t * 1.12, .045), 22, 12, blood, closed=False, a0=48, a1=132, back=True)
    surf(m, lambda a, t: body_at(a, -.34 + t * .34, .07 + .02 * math.sin(t * math.pi)), 40, 3, lambda p, a, t: mix(APRON, OLD, .3 + nz(p, 2) * .5))
    for s in (-1, 1):  # straps over the shoulders, bow at the back
        m.tube([body_at(math.radians(90 - s * 32), z, .05) for z in (.9, 1.1, 1.25, 1.34)] + [(s * .5, -.1, 1.5), (s * .52, -.42, 1.3), (s * .4, -.62, .8), (s * .1, -.62, -.1)], .07, APRON, P, 6)
        m.tube([(0, -.68, -.15), (s * .5, -.8, .05), (s * .55, -.82, -.2), (0, -.7, -.2), (s * .35, -.9, -1.0), (s * .5, -1.05, -1.6)], .06, APRON, P, 6)
    # collar, watch, keys
    surf(m, lambda a, t: (math.cos(a) * (.38 + .22 * (1 - t)), math.sin(a) * (.36 + .2 * (1 - t)) + .08, 1.36 + t * .3), 26, 3, lambda p, a, t: mix(APRON, OLD, .2 + nz(p, 3) * .6), back=True)
    m.cyl(.42, .72, .62, .13, .05, BRASS, M, 14, axis="y")
    m.cyl(.42, .765, .62, .1, .02, col(222, 220, 190), P, 14, axis="y")
    for i in range(4):
        m.box(-.72 + i * .05, .52, -.95 - i * .06, .04, .04, .42, BRASS, M)
    ring = [(-.66 + math.cos(k / 10 * math.tau) * .16, .52, -.5 + math.sin(k / 10 * math.tau) * .16) for k in range(11)]
    m.tube(ring, .025, IRON, M, 5)
    return m


def limb(m, pts, radii, colour, n=14, sub=5):
    """tapering limb through points, smooth"""
    P3 = [Vector(p) for p in pts]

    def at(t):
        x = min(t * (len(P3) - 1), len(P3) - 1 - 1e-6)
        i = int(x)
        k = x - i
        a, b, c, d = P3[max(0, i - 1)], P3[i], P3[i + 1], P3[min(len(P3) - 1, i + 2)]
        p = .5 * ((2 * b) + (c - a) * k + (2 * a - 5 * b + 4 * c - d) * k * k + (3 * b - a - 3 * c + d) * k ** 3)
        return p, radii[i] + (radii[i + 1] - radii[i]) * k

    def fn(a, t):
        p, r = at(t)
        q = at(min(1, t + .02))[0] - at(max(0, t - .02))[0]
        q.normalize()
        u = q.cross(Vector((0, 1, 0)))
        u.normalize()
        w = u.cross(q)
        return p + (u * math.cos(a) + w * math.sin(a)) * r
    surf(m, fn, n, (len(pts) - 1) * sub, colour)
    p, r = at(0)
    m.lathe(p.x, p.y, [(r, p.z - r * .1), (r * .97, p.z + r * .1), (r * .75, p.z + r * .5), (r * .15, p.z + r * .72)], colour(p, 0, 0), P, n)
    p, r = at(1)
    m.lathe(p.x, p.y, [(r * .2, p.z - r * .8), (r * .8, p.z - r * .45), (r, p.z), (r * .6, p.z + r * .4)], colour(p, 0, 1), P, 10)


def arm(s):
    """s = 1: her right side (+X). The shoulder sits towards the body; the fingers end below the knees"""
    m = Mesh(161 + s)
    x = -s * .92
    # puffed sleeve
    surf(m, lambda a, t: (x + math.cos(a) * (.3 + .3 * math.sin(math.pi * min(1, t * .92 + .08))) * (1 + .05 * math.cos(a * 11)) + s * .08,
                          math.sin(a) * (.28 + .28 * math.sin(math.pi * min(1, t * .92 + .08))) * (1 + .05 * math.cos(a * 11)), .35 + t * 1.02), 33, 9,
         lambda p, a, t: tuple(q * (.86 + .16 * math.cos(a * 11)) for q in mix(DRESS, OLD, nz(p, 2) * .7)))
    m.cyl(x + s * .08, 0, .24, .33, .16, APRON, P, 18)
    m.lathe(x + s * .08, 0, [(.42, 1.28), (.34, 1.42), (.18, 1.5), (.04, 1.52)], DRESS, P, 18)  # shoulder

    def flesh(p, a, t):
        c = mix(SKIN, OLD, nz(p, 2.6) * .9 + max(0, t - .6))
        if .52 < t < .84:  # bandage
            c = mix(GAUZE, BLOOD, nz(p, 2.2, 5) * 1.4 - .1)
            c = tuple(q * (.84 + .16 * (math.sin(p[2] * 26 + p[0] * 5) > 0)) for q in c)
        return c
    hand = (x + s * .34, .62, -2.5)
    limb(m, [(x + s * .05, 0, .5), (x + s * .2, -.06, -.3), (x + s * .3, -.02, -1.0), (x + s * .34, .3, -1.8), hand], [.27, .2, .19, .17, .12], flesh)
    m.lathe(x + s * .3, -.02, [(.05, -1.2), (.2, -1.08), (.23, -.98), (.19, -.86), (.05, -.78)], SKIN, P, 12)
    # hand: a flat palm, five long fingers; on the right they end in needles
    m.push(hand[0], hand[1], hand[2], rx=16, ry=s * 4)
    m.box(0, 0, -.52, .2, .46, .6, SKIN, P, .08, taper=.7)
    for i in range(5):
        y = -.2 + i * .1
        if i == 4:
            pts = [(0, .2, -.15), (0, .42, -.36), (0, .5, -.7)]
        else:
            pts = [(0, y, -.48), (s * .06, y * 1.5, -.95), (-s * .02, y * 1.8, -1.35 - .1 * (i in (1, 2)))]
        m.tube(pts, .055, mix(SKIN, OLD, .3), P, 7)
        q = pts[-1]
        if s > 0:
            m.cyl(q[0], q[1], q[2] - .34, .062, .36, col(170, 196, 120), "Glass", 9)
            m.cyl(q[0], q[1], q[2] - .4, .075, .07, STEEL, M, 9)
            m.cyl(q[0], q[1], q[2] - .85, .008, .46, STEEL, M, 6, r2=.022)
        else:
            m.cyl(q[0], q[1], q[2] - .2, .01, .22, OLD, P, 7, r2=.05)
    m.pop()
    return m


@kit
def matron_arm_r():
    return arm(1)


@kit
def matron_arm_l():
    return arm(-1)


@kit
def matron_head():
    """long face under a bandage, sewn mouth, starched cap with a veil and a round lamp on the forehead"""
    m = Mesh(163)
    g = lambda x, z, cx, cz, r: math.exp(-(((x - cx) ** 2 + (z - cz) ** 2) / r ** 2))

    def dent(x, z):
        eyes = g(x, z, .24, .1, .17) + g(x, z, -.24, .1, .17)
        cheeks = g(x, z, .36, -.36, .2) + g(x, z, -.36, -.36, .2)
        return eyes, cheeks

    def face(a, t):
        h = math.pi * (t - .5)
        x, y, z = math.cos(a) * math.cos(h), math.sin(a) * math.cos(h), math.sin(h)
        jaw = 1 - max(0, -z) * .42
        px, py, pz = x * .56 * jaw, y * .66 * (1 - max(0, -z) * .2), z * .92
        if y > 0:
            e, c = dent(px, pz)
            py -= e * .17 + c * .13
            py += g(px, pz, 0, -.06, .09) * .1 + g(px, pz, 0, -.2, .1) * .15  # nose
            py += g(px, pz, 0, -.72, .2) * .1 + math.exp(-((pz - .27) / .07) ** 2) * .05 * (abs(px) < .45)
            py -= math.exp(-((pz + .45) / .05) ** 2) * .05 * (abs(px) < .3)
        return (px, py, pz)

    def skin(p, a, t):
        c = mix(SKIN, OLD, nz(p, 3) * .7)
        if p[1] > 0:
            e, k = dent(p[0], p[2])
            c = mix(c, BLACK, e * 1.25)
            c = mix(c, OLD, k * .7)
            if abs(p[2] + .45) < .05 and abs(p[0]) < .3:
                c = BLOOD
        return c
    surf(m, face, 48, 36, skin)
    for s in (-1, 1):  # what looks out of the dark
        m.lathe(s * .24, .42, [(.01, .05), (.04, .07), (.05, .1), (.04, .13), (.01, .15)], col(196, 240, 130), "Neon", 9)
    for i in range(7):  # the thread
        x = -.24 + i * .08
        y = .5 - abs(x) * .28
        m.tube([(x - .02, y - .02, -.37), (x, y + .05, -.45), (x + .02, y - .02, -.53)], .014, BLACK, P, 5)
    m.push(0, 0, .3, rx=8, ry=-5)  # bandage over the brow
    surf(m, lambda a, t: (math.cos(a) * (.575 + .02 * math.sin(t * 19)), math.sin(a) * (.64 + .02 * math.sin(t * 19)), -.02 + t * .3), 36, 8,
         lambda p, a, t: mix(GAUZE, BLOOD, g(p[0], p[2], .3, .1, .22) * (p[1] > 0) + nz(p, 3) * .35))
    m.pop()
    # hair pinned back, cap, veil
    m.lathe(0, -.42, [(.05, .1), (.3, .2), (.38, .45), (.3, .7), (.05, .8)], HAIR, P, 14)
    surf(m, lambda a, t: (math.cos(a) * (.58 + .2 * t) * (1 + .1 * abs(math.cos(a))), math.sin(a) * (.5 + .1 * t) - .1, .56 + t * .5 + .1 * math.cos(a * 2) * t), 30, 5,
         lambda p, a, t: mix(APRON, OLD, nz(p, 2) * .7), back=True)
    surf(m, lambda a, t: (math.cos(a) * .7 * t, math.sin(a) * .55 * t - .1, .98 - .1 * t), 30, 2, lambda p, a, t: mix(APRON, OLD, nz(p, 2) * .7))
    m.box(0, .44, .7, .3, .03, .07, col(60, 110, 92), P)

    def veil(a, t):
        k = 1 + .09 * math.cos(a * 13) * t
        r = .66 + t * .34
        return (math.cos(a) * r * k, math.sin(a) * (r - .06) * k - .08 - t * .28, .78 - t * 2.7 + nz((math.cos(a) * 4, a, 0), 1.7) * .35 * (t > .95))
    surf(m, veil, 44, 16, lambda p, a, t: tuple(q * (.8 + .2 * math.cos(a * 13)) for q in mix(APRON, OLD, .1 + t * .45 + nz(p, 1.6) * .6)), closed=False, a0=178, a1=362, back=True)
    # lamp
    m.push(.16, .6, .5, rx=-82)
    m.lathe(0, 0, [(.06, -.05), (.17, 0), (.22, .09), (.23, .12)], STEEL, M, 20)
    m.cyl(0, 0, .09, .18, .03, col(224, 250, 190), "Neon", 18)
    m.pop()
    m.tube([(.16, .56, .5), (.45, .35, .56), (.6, 0, .6), (.45, -.45, .62)], .03, IRON, M, 6)
    return m


@kit
def tomas():
    """Tomas Wren, the night porter: an old man in a long uniform coat with a lantern. Stands on the floor, looks to +Y"""
    m = Mesh(164)
    COAT, TRIM, FACE, GREY = col(48, 66, 62), col(150, 124, 66), col(190, 152, 126), col(172, 170, 162)
    for s in (-1, 1):  # trousers and shoes
        limb(m, [(s * .3, 0, 1.7), (s * .3, .03, .9), (s * .32, 0, .22)], [.27, .22, .2], lambda p, a, t: mix(col(44, 44, 46), OLD, nz(p, 2) * .4), 12, 4)
        m.box(s * .32, .16, 0, .34, .82, .26, col(28, 24, 22), P, .1)
    prof = [(1.0, .82, .64), (1.9, .7, .54), (2.6, .62, .46), (3.3, .72, .5), (3.85, .76, .44), (4.12, .52, .34), (4.3, .24, .24)]

    def coat(a, t, out=0):
        z = 1.0 + t * 3.3
        rx, ry = lerp(prof, z)
        w = 1 + .05 * math.cos(a * 7) * max(0, (2.4 - z) / 1.4)
        return (math.cos(a) * (rx * w + out), math.sin(a) * (ry * w + out), z)
    surf(m, coat, 40, 22, lambda p, a, t: tuple(q * (.88 + .14 * math.cos(a * 7) * (p[2] < 2.4)) for q in mix(COAT, BLACK, nz(p, 1.6) * .5)), back=True)
    surf(m, lambda a, t: coat(a, (1.45 + t * .16) / 3.3, .03), 36, 1, lambda p, a, t: col(40, 30, 24))
    m.box(0, .5, 2.44, .24, .05, .2, TRIM, M, .02)
    for i in range(4):
        for s in (-1, 1):
            z = 2.8 + i * .28
            m.cyl(s * .17, lerp(prof, z)[1] * .97, z, .045, .04, TRIM, M, 9, axis="y")
    surf(m, lambda a, t: (math.cos(a) * (.27 + .1 * (1 - t)), math.sin(a) * (.27 + .08 * (1 - t)), 4.08 + t * .26), 22, 2, lambda p, a, t: mix(COAT, BLACK, .3), back=True)
    m.lathe(0, .04, [(.27, 4.05), (.23, 4.25), (.22, 4.6)], FACE, P, 14)
    # arms: the right one holds a lantern forward, the left one hangs
    sleeve = lambda p, a, t: mix(COAT, BLACK, nz(p, 2) * .5 + .1)
    limb(m, [(.62, 0, 3.8), (.86, .06, 3.2), (.9, .32, 2.75), (.74, .86, 2.7)], [.24, .21, .18, .16], sleeve, 14, 6)
    limb(m, [(-.62, 0, 3.8), (-.84, -.02, 3.1), (-.86, .06, 2.5), (-.8, .2, 1.95)], [.24, .21, .18, .16], sleeve, 14, 6)
    for x, y, z in ((.72, .98, 2.66), (-.79, .24, 1.74)):
        m.lathe(x, y, [(.04, z - .17), (.13, z - .1), (.15, z), (.11, z + .11), (.03, z + .15)], FACE, P, 11)
    m.lathe(.72, 1.0, [(.16, 1.72), (.2, 1.76), (.18, 1.84), (.05, 1.86)], BRASS, M, 14)
    m.cyl(.72, 1.0, 1.86, .13, .4, col(255, 206, 130), "Neon", 12)
    m.lathe(.72, 1.0, [(.2, 2.24), (.2, 2.28), (.1, 2.4), (.03, 2.44)], BRASS, M, 14)
    m.tube([(.56, 1.0, 2.26), (.56, 1.0, 2.5), (.72, 1.0, 2.62), (.88, 1.0, 2.5), (.88, 1.0, 2.26)], .02, IRON, M, 5)
    # head
    m.push(0, .06, 4.82, rx=4)

    def face(a, t):
        h = math.pi * (t - .5)
        x, y, z = math.cos(a) * math.cos(h), math.sin(a) * math.cos(h), math.sin(h)
        px, py, pz = x * .4 * (1 - max(0, -z) * .28), y * .45, z * .56
        if y > 0:
            g = lambda cx, cz, r: math.exp(-(((px - cx) ** 2 + (pz - cz) ** 2) / r ** 2))
            py -= (g(.15, .07, .09) + g(-.15, .07, .09)) * .06 + (g(.24, -.2, .12) + g(-.24, -.2, .12)) * .04
            py += g(0, -.08, .07) * .13 + g(0, .02, .05) * .05 + g(0, -.45, .12) * .05 + math.exp(-((pz - .17) / .045) ** 2) * .035 * (abs(px) < .3)
        return (px, py, pz)

    def tint(p, a, t):
        c = mix(FACE, col(150, 96, 82), nz(p, 5) * .6)
        for s in (-1, 1):
            if p[1] > 0:
                d = math.hypot(p[0] - s * .15, p[2] - .07)
                c = mix(c, col(96, 66, 56), 1.1 - d / .1)
        return c
    surf(m, face, 40, 30, tint)
    for s in (-1, 1):
        m.lathe(s * .15, .335, [(.01, .02), (.045, .035), (.055, .07), (.045, .105), (.01, .12)], col(226, 222, 206), P, 10)
        m.lathe(s * .15, .34, [(.062, .078), (.062, .09), (.05, .118), (.01, .134)], mix(FACE, col(120, 80, 70), .35), P, 10)
        m.cyl(s * .15, .385, .06, .022, .012, col(40, 52, 60), P, 9, axis="y")
        m.tube([(s * .06, .44, .17), (s * .15, .45, .2), (s * .25, .38, .15)], .03, GREY, P, 6)
        m.tube([(s * .01, .47, -.2), (s * .12, .46, -.23), (s * .21, .38, -.3)], .045, GREY, P, 7)
        m.lathe(s * .41, 0, [(.02, -.12), (.07, -.06), (.08, .04), (.03, .11)], FACE, P, 9)
        m.tube([(s * .37, .05, .16), (s * .4, -.08, .05), (s * .36, -.2, -.12)], .06, GREY, P, 6)
    m.tube([(-.09, .425, -.33), (0, .43, -.32), (.09, .425, -.33)], .014, col(110, 60, 54), P, 5)
    # cap
    surf(m, lambda a, t: (math.cos(a) * (.43 + .1 * t * t), math.sin(a) * (.47 + .1 * t * t), .2 + t * .26), 30, 4, lambda p, a, t: mix(COAT, BLACK, .15 + (t < .3) * .5))
    m.lathe(0, 0, [(.53, .46), (.42, .55), (.1, .6)], COAT, P, 26)
    surf(m, lambda a, t: (math.cos(a) * (.44 + .1 * t), math.sin(a) * (.46 + .3 * t), .24 - t * .1), 18, 3, lambda p, a, t: col(22, 22, 24), closed=False, a0=25, a1=155, back=True)
    m.cyl(0, .55, .34, .07, .03, TRIM, M, 12, axis="y")
    m.pop()
    return m
