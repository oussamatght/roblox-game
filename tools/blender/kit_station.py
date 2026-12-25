"""Reusable kit of the Greywood police station: every function returns a Mesh. Origin = middle of the foot (wall pieces:
the point on the wall at floor height, facing -Y). All designs are original."""
import math
from meshlib import Mesh, col

WALNUT, OAK, PALE = col(92, 58, 38), col(134, 92, 56), col(168, 132, 92)
BRASS, IRON, STEEL = col(176, 138, 66), col(52, 54, 58), col(132, 138, 144)
GREEN, DARKGREEN, CREAM = col(92, 122, 104), col(48, 70, 60), col(196, 186, 160)
OLIVE, NAVY, RED, BLACK = col(104, 108, 84), col(42, 54, 84), col(150, 38, 32), col(24, 24, 26)
PAPER, BONE, RUST = col(214, 206, 184), col(222, 216, 200), col(104, 66, 48)
W, M, P, F, C = "Wood", "Metal", "SmoothPlastic", "Fabric", "Concrete"
KIT = {}


def kit(fn):
    KIT[fn.__name__] = fn
    return fn


def vary(m, c, a, b):
    """the same colour, lighter or darker"""
    k = m.rng.uniform(a, b)
    return tuple(q * k for q in c)


def sheets(m, x, y, z, n, spread=0.5, c=PAPER):
    for i in range(n):
        m.push(x + m.rng.uniform(-spread, spread), y + m.rng.uniform(-spread, spread), z + i * 0.012, rz=m.rng.uniform(-40, 40))
        m.box(0, 0, 0, 0.62, 0.86, 0.012, vary(m, c, .86, 1), P)
        m.pop()


@kit
def desk():
    m = Mesh(2)
    m.box(0, 0, 2.62, 5.6, 2.7, 0.2, WALNUT, W, 0.06)
    m.box(0, 0, 2.5, 5.3, 2.4, 0.12, tuple(q * .7 for q in WALNUT), W)
    for x in (-2, 2):
        m.box(x, 0, 0.18, 1.35, 2.3, 2.34, OAK, W, 0.05)
        m.box(x, 0, 0, 1.2, 2.1, 0.2, BLACK, W)
        for i in range(3):
            m.box(x, -1.18, 0.36 + i * 0.72, 1.12, 0.08, 0.62, WALNUT, W, 0.04)
            m.cyl(x - 0.22, -1.29, 0.67 + i * 0.72, 0.045, 0.44, BRASS, M, 6, axis="x")
    m.box(0, 0.95, 0.9, 2.7, 0.1, 1.6, OAK, W)
    return m


@kit
def desk_broken():
    m = Mesh(3)
    m.push(0, 0, 0, ry=17)
    m.box(0, 0, 1.7, 5.6, 2.7, 0.2, WALNUT, W, 0.06)
    m.pop()
    m.box(-2, 0, 0, 1.35, 2.3, 2.3, OAK, W, 0.05)
    m.push(1.9, -0.5, 0.0, rx=8, rz=24)
    m.box(0, 0, 0, 1.35, 2.3, 0.7, OAK, W, 0.05)
    m.pop()
    for i in range(6):
        m.push(m.rng.uniform(-1, 3), m.rng.uniform(-2, 1.4), 0.05, rz=m.rng.uniform(0, 180), ry=m.rng.uniform(-8, 8))
        m.box(0, 0, 0, m.rng.uniform(.8, 2.2), 0.22, 0.12, OAK, W)
        m.pop()
    sheets(m, 0.4, -1.2, 0.02, 9, 1.6)
    return m


@kit
def office_chair():
    m = Mesh(4)
    for i in range(5):
        a = i / 5 * math.tau
        m.tube([(0, 0, .5), (math.cos(a) * .95, math.sin(a) * .95, .28)], 0.07, IRON, M, 6)
        m.cyl(math.cos(a) * .95, math.sin(a) * .95 - .06, .14, .14, .12, BLACK, P, 8, axis="y")
    m.cyl(0, 0, .45, .09, 1.1, STEEL, M, 8)
    m.box(0, 0, 1.5, 1.7, 1.65, .34, col(70, 44, 36), F, .13)
    m.push(0, .78, 1.9, rx=-10)
    m.box(0, 0, 0, 1.55, .26, 1.75, col(70, 44, 36), F, .12)
    m.pop()
    for x in (-.92, .92):
        m.tube([(x, .5, 1.6), (x, .5, 2.4), (x, -.5, 2.4)], .06, IRON, M, 6)
    return m


@kit
def chair_wood():
    m = Mesh(5)
    m.box(0, 0, 1.55, 1.5, 1.5, .14, OAK, W, .05)
    for x in (-.62, .62):
        m.box(x, -.6, 0, .16, .16, 1.55, OAK, W)
        m.box(x, .62, 0, .16, .16, 3.3, OAK, W, taper=.8)
        m.box(x, 0, .7, .08, 1.2, .1, OAK, W)
    for z in (2.15, 2.65, 3.1):
        m.box(0, .62, z, 1.2, .1, .3, OAK, W, .03)
    return m


@kit
def crt():
    m = Mesh(6)
    case = col(168, 160, 138)
    m.box(0, 0, 0, 1.0, .9, .18, case, P, .05)
    m.box(0, -.12, .2, 1.72, .5, 1.42, case, P, .08)
    m.push(0, .5, .32)
    m.box(0, 0, 0, 1.36, .95, 1.14, tuple(q * .88 for q in case), P, .1, taper=.86)
    m.pop()
    m.box(0, -.375, .42, 1.36, .03, 1.02, col(20, 30, 28), "Glass", .01)
    m.box(.62, -.38, .28, .1, .03, .05, col(90, 220, 120), "Neon")
    m.push(0, -1.15, 0)
    m.box(0, 0, 0, 1.66, .58, .12, case, P, .04)
    for r in range(4):
        m.box(0, -.2 + r * .13, .12, 1.5, .1, .05, tuple(q * .72 for q in case), P)
    m.pop()
    return m


@kit
def phone():
    m = Mesh(7)
    m.box(0, 0, 0, .8, .86, .26, BLACK, P, .06, taper=.86)
    m.cyl(0, -.06, .26, .25, .05, col(190, 184, 160), P, 14)
    m.box(0, .22, .32, .95, .2, .16, BLACK, P, .05)
    for x in (-.42, .42):
        m.cyl(x, .22, .2, .14, .16, BLACK, P, 8)
    m.tube([(-.4, .1, .1), (-.75, .1, .04), (-.6, -.4, .04), (-.9, -.7, .04)], .03, BLACK, P, 5)
    return m


@kit
def cabinet():
    m = Mesh(8)
    m.box(0, 0, 0, 1.6, 2, 4.6, OLIVE, M, .05)
    for i in range(4):
        z = .16 + i * 1.1
        m.box(0, -1.03, z, 1.42, .09, 1.0, tuple(q * 1.08 for q in OLIVE), M, .03)
        m.box(0, -1.09, z + .62, .5, .04, .2, PAPER, P)
        m.box(0, -1.13, z + .38, .5, .1, .08, STEEL, M, .02)
    return m


@kit
def cabinet_open():
    m = cabinet()
    m.box(0, -1.75, 2.36, 1.42, 1.5, .1, OLIVE, M)
    for x in (-.68, .68):
        m.box(x, -1.75, 2.36, .06, 1.5, .8, OLIVE, M)
    m.box(0, -2.5, 2.36, 1.42, .09, 1.0, OLIVE, M, .03)
    for i in range(8):
        m.push(0, -1.2 - i * .15, 2.46, rx=m.rng.uniform(-10, 10))
        m.box(0, 0, 0, 1.2, .05, .86, vary(m, PALE, .75, 1), P)
        m.pop()
    return m


@kit
def locker():
    m = Mesh(9)
    m.box(0, 0, 0, 1.7, 1.7, 7, DARKGREEN, M, .04)
    m.box(0, -.88, .25, 1.5, .08, 6.5, GREEN, M, .03)
    for z in (1.2, 5.4):
        for i in range(4):
            m.box(0, -.94, z + i * .2, .9, .05, .07, BLACK, M)
    m.box(.55, -.97, 3.4, .1, .12, .5, STEEL, M, .03)
    m.box(0, -.94, 6.2, .5, .03, .22, PAPER, P)
    return m


@kit
def locker_open():
    m = Mesh(10)
    for x in (-.82, .82):
        m.box(x, 0, 0, .06, 1.7, 7, DARKGREEN, M)
    m.box(0, .82, 0, 1.7, .06, 7, tuple(q * .6 for q in DARKGREEN), M)
    for z in (0, 5.6, 6.94):
        m.box(0, 0, z, 1.7, 1.7, .06, DARKGREEN, M)
    m.push(-.82, -.85, 0, rz=-108)
    m.box(.78, 0, .1, 1.5, .08, 6.7, GREEN, M, .03)
    m.pop()
    m.tube([(-.8, 0, 5.2), (.8, 0, 5.2)], .05, STEEL, M, 6)
    m.push(.15, 0, 2.6, rz=8)
    m.box(0, 0, 0, .95, .5, 2.4, NAVY, F, .16, taper=.8)
    m.pop()
    m.box(.1, -.1, .06, .9, 1.1, .4, BLACK, F, .12)
    return m


@kit
def bench():
    m = Mesh(11)
    for y in (-.45, 0, .45):
        m.box(0, y, 1.5, 7, .38, .14, OAK, W, .04)
    for x in (-2.8, 2.8):
        m.box(x, 0, 0, .16, 1.1, 1.5, IRON, M, .03)
        m.box(x, 0, 0, .5, 1.5, .1, IRON, M)
    return m


@kit
def pew():
    """long waiting bench with a back, for the lobby"""
    m = Mesh(12)
    m.box(0, 0, 1.45, 8, 1.7, .18, WALNUT, W, .06)
    m.push(0, .78, 1.6, rx=-8)
    m.box(0, 0, 0, 8, .16, 2.1, WALNUT, W, .06)
    for i in range(9):
        m.box(-3.6 + i * .9, -.11, .25, .5, .08, 1.5, OAK, W, .03)
    m.pop()
    for x in (-3.9, 0, 3.9):
        m.box(x, .05, 0, .24, 1.7, 1.45, WALNUT, W, .05)
        if x:
            m.box(x, -.05, 2.3, .3, 1.6, .16, WALNUT, W, .05)
            m.box(x, -.75, 1.6, .22, .2, .75, WALNUT, W)
    return m


@kit
def reception():
    """the great U-shaped desk of the lobby"""
    m = Mesh(13)
    def run(x, y, l, along):
        sx, sy = (l, 1.5) if along == "x" else (1.5, l)
        m.box(x, y, 0, sx + .3, sy + .3, .45, tuple(q * .55 for q in WALNUT), W, .05)
        m.box(x, y, .45, sx, sy, 3.0, WALNUT, W, .04)
        m.box(x, y, 3.4, sx + .5, sy + .5, .24, col(60, 66, 62), "Marble", .08)
        n = max(2, round(l / 2.2))
        for i in range(n):
            t = -l / 2 + (i + .5) * l / n
            for s in (-1, 1):
                a = (x + t, y + s * .77) if along == "x" else (x + s * .77, y + t)
                b = (l / n * .72, .1) if along == "x" else (.1, l / n * .72)
                m.box(a[0], a[1], .85, b[0], b[1], 2.2, OAK, W, .05)
    run(0, -4, 17, "x")
    run(-7.75, .75, 8, "y")
    run(7.75, .75, 8, "y")
    m.cyl(0, -5.35, 1.95, .95, .12, BRASS, M, 24, axis="y")
    m.cyl(0, -5.42, 1.95, .62, .1, col(60, 66, 62), M, 6, axis="y")
    m.box(0, -3.2, 2.5, 15, 1.2, .14, OAK, W, .04)
    return m


@kit
def filing_shelf():
    m = Mesh(14)
    for x in (-2.4, 2.4):
        for y in (-.8, .8):
            m.box(x, y, 0, .16, .16, 7.6, IRON, M)
    for i in range(5):
        z = .3 + i * 1.75
        m.box(0, 0, z, 4.9, 1.75, .1, STEEL, M)
        if i < 4:
            x = -2.1
            while x < 1.7:
                w = m.rng.uniform(.7, 1.25)
                if m.rng.random() < .8:
                    m.push(x + w / 2, m.rng.uniform(-.1, .1), z + .1, rz=m.rng.uniform(-7, 7))
                    h = m.rng.uniform(.7, 1.2)
                    m.box(0, 0, 0, w, 1.35, h, vary(m, PALE, .7, 1.05), "Cardboard", .02)
                    m.box(0, -.69, h * .4, w * .6, .02, .25, PAPER, P)
                    m.pop()
                x += w + .08
    return m


@kit
def safe():
    m = Mesh(15)
    m.box(0, 0, 0, 2.6, 2.4, 3.2, col(44, 52, 50), M, .12)
    m.box(0, -1.24, .3, 2.1, .16, 2.6, col(58, 68, 64), M, .06)
    m.cyl(-.35, -1.5, 1.75, .3, .2, STEEL, M, 18, axis="y")
    m.cyl(.45, -1.55, 1.7, .08, .26, BRASS, M, 8, axis="y")
    for a in range(4):
        m.push(.45, -1.55, 1.7, ry=a * 90)
        m.box(0, 0, .05, .08, .08, .45, BRASS, M)
        m.pop()
    m.box(-.35, -1.35, 2.35, .7, .05, .3, col(60, 200, 110), "Neon")
    return m


@kit
def corkboard():
    m = Mesh(16)
    m.box(0, -.07, 3.2, 6.2, .14, 4, OAK, W, .04)
    m.box(0, -.16, 3.4, 5.8, .04, 3.6, col(150, 112, 74), F)
    pins = []
    for i in range(15):
        x, z = m.rng.uniform(-2.5, 2.4), m.rng.uniform(3.6, 6.3)
        pins.append((x, z))
        m.push(x, -.2 - i * .004, z, ry=m.rng.uniform(-14, 14))
        m.box(0, 0, 0, m.rng.uniform(.5, .9), .01, m.rng.uniform(.5, .85), vary(m, PAPER, .6, 1), P)
        m.pop()
    for a, b in zip(pins[::2], pins[1::2]):
        m.tube([(a[0], -.3, a[1] + .5), (b[0], -.3, b[1] + .5)], .02, RED, F, 4)
    return m


@kit
def wall_clock():
    """stopped at 3:17"""
    m = Mesh(17)
    m.cyl(0, -.3, 0, 1.25, .3, WALNUT, W, 28, axis="y")
    m.cyl(0, -.34, 0, 1.08, .06, BONE, P, 28, axis="y")
    for i in range(12):
        a = i / 12 * math.tau
        m.push(math.sin(a) * .9, -.36, math.cos(a) * .9, ry=math.degrees(a))
        m.box(0, 0, -.08, .05, .02, .16, BLACK, P)
        m.pop()
    for ang, l, w in ((360 * (3 + 17 / 60) / 12, .55, .09), (360 * 17 / 60, .86, .06)):
        m.push(0, -.39, 0, ry=ang)
        m.box(0, 0, 0, w, .03, l, BLACK, M)
        m.pop()
    return m


@kit
def lamp_tube():
    """ceiling lamp: origin at the ceiling, hangs down"""
    m = Mesh(18)
    for x in (-1.6, 1.6):
        m.tube([(x, 0, 0), (x, 0, -.8)], .03, IRON, M, 5)
    m.box(0, 0, -1.05, 4.6, .7, .26, col(176, 180, 172), M, .06)
    for y in (-.17, .17):
        m.cyl(-2.1, y, -1.12, .09, 4.2, col(236, 244, 232), "Neon", 8, axis="x")
    return m


@kit
def lamp_tube_dead():
    m = Mesh(19)
    m.push(0, 0, -.4, ry=23, rx=9)
    m.box(0, 0, -.75, 4.6, .7, .26, col(140, 142, 134), M, .06)
    m.cyl(-2.1, .17, -.84, .09, 2.4, col(120, 124, 118), "Glass", 8, axis="x")
    m.pop()
    m.tube([(-1.6, 0, 0), (-1.6, 0, -.5)], .03, IRON, M, 5)
    m.tube([(1.6, 0, 0), (1.9, .2, -.7), (1.5, .1, -1.3)], .025, BLACK, P, 5)
    return m


@kit
def lamp_wall():
    m = Mesh(20)
    m.box(0, -.12, 0, .7, .24, 1.0, BRASS, M, .05)
    m.tube([(0, -.2, .5), (0, -.75, .55), (0, -.8, .85)], .06, BRASS, M, 6)
    m.lathe(0, -.8, [(.16, .8), (.5, 1.15), (.42, 1.55), (.12, 1.7)], col(255, 214, 150), "Neon", 12)
    return m


@kit
def lamp_red():
    m = Mesh(21)
    m.box(0, -.15, 0, .7, .3, .5, IRON, M, .06)
    m.push(0, -.45, .25, rx=90)
    m.lathe(0, 0, [(.3, -.15), (.3, .1), (.2, .28), (.02, .34)], col(255, 44, 30), "Neon", 12)
    m.pop()
    for a in (-.2, .2):
        m.tube([(a, -.2, .6), (a, -.85, .6), (a, -.85, -.1), (a, -.2, -.1)], .025, IRON, M, 5)
    return m


@kit
def radiator():
    m = Mesh(22)
    for i in range(9):
        m.box(-1.8 + i * .45, -.35, .35, .34, .55, 2.5, col(170, 166, 150), M, .12)
    m.cyl(-2.1, -.35, .55, .08, 4.2, STEEL, M, 8, axis="x")
    m.tube([(2.1, -.35, .6), (2.4, -.35, .6), (2.4, -.35, 0)], .08, STEEL, M, 7)
    return m


@kit
def door_wood():
    """leaf, hinge on the left edge at the origin, 4.6 wide, 8.4 high, frosted window"""
    m = Mesh(23)
    w, h, t = 4.6, 8.4, .26
    for x, sx in ((.35, .7), (w - .35, .7)):
        m.box(x, 0, 0, sx, t, h, WALNUT, W, .03)
    for z, sz in ((0, 1.1), (3.6, .7), (h - .7, .7)):
        m.box(w / 2, 0, z, w - 1.4, t, sz, WALNUT, W, .02)
    m.box(w / 2, 0, 1.1, w - 1.4, .12, 2.5, OAK, W)
    m.box(w / 2, 0, 1.45, w - 2.1, .2, 1.8, WALNUT, W, .06)
    m.box(w / 2, 0, 4.3, w - 1.4, .08, h - 5, col(150, 168, 160), "Glass")
    for s in (-1, 1):
        m.box(w - .35, s * .16, 3.5, .34, .04, 1.0, BRASS, M, .02)
        m.lathe(w - .35, s * .34, [(.05, 3.95), (.15, 4.02), (.15, 4.18), (.05, 4.25)], BRASS, M, 10)
    return m


@kit
def door_metal():
    m = Mesh(24)
    w, h, t = 4.6, 8.4, .3
    m.box(w / 2, 0, 0, w, t, h, col(84, 96, 92), M, .04)
    for s in (-1, 1):
        for z, sz in ((.5, 2.9), (4.0, 1.0)):
            m.box(w / 2, s * .17, z, w - 1, .06, sz, col(98, 110, 104), M, .03)
        m.box(w / 2, s * .18, 5.6, 1.7, .06, 1.7, IRON, M, .03)
        m.box(w / 2, s * .2, 5.75, 1.4, .05, 1.4, col(96, 118, 112), "Glass")
        m.box(w - .5, s * .3, 3.7, .5, .3, .14, STEEL, M, .04)
        for i in range(7):
            for z in (.18, h - .3):
                m.cyl(.35 + i * .65, s * .17 - .03, z, .06, .06, STEEL, M, 6, axis="y")
    return m


@kit
def door_cell():
    """sliding barred gate 5 wide"""
    m = Mesh(25)
    for z in (.1, 3.4, 4.2, 8.1):
        m.box(0, 0, z, 5, .3, .26, IRON, M, .04)
    for i in range(10):
        m.cyl(-2.3 + i * .51, 0, .1, .085, 8.2, IRON, M, 7)
    m.box(2.0, 0, 3.6, .8, .5, .66, STEEL, M, .06)
    return m


@kit
def bars():
    """barred wall, 5 wide, 11.4 high"""
    m = Mesh(26)
    for z in (0, 3.6, 8.4, 11.1):
        m.box(0, 0, z, 5, .34, .3, IRON, M, .04)
    for i in range(10):
        m.cyl(-2.25 + i * .5, 0, 0, .085, 11.3, IRON, M, 7)
    return m


@kit
def bunk():
    m = Mesh(27)
    for z in (1.6, 5.2):
        m.box(0, 0, z, 6.4, 2.7, .16, IRON, M, .03)
        m.box(0, 0, z + .16, 6.1, 2.5, .42, col(120, 116, 98), F, .14)
        m.box(-2.4, 0, z + .5, 1.2, 2, .34, col(156, 150, 130), F, .14)
    m.push(.6, -.5, 2.16, rz=4)
    m.box(0, 0, 0, 3.6, 2.4, .16, col(86, 70, 58), F, .06)
    m.pop()
    for x in (-3.1, 3.1):
        for y in (-1.25, 1.25):
            m.box(x, y, 0, .16, .16, 6.4, IRON, M)
    return m


@kit
def toilet():
    m = Mesh(28)
    m.lathe(0, 0, [(.5, 0), (.42, .4), (.62, 1.1), (.72, 1.35), (.72, 1.45)], STEEL, M, 14)
    m.cyl(0, 0, 1.46, .5, .02, BLACK, M, 14)
    m.box(0, .75, 0, 1.5, .5, 3, STEEL, M, .08)
    m.lathe(0, .4, [(.1, 2.9), (.45, 3.0), (.5, 3.1)], STEEL, M, 12)
    return m


@kit
def generator():
    m = Mesh(29)
    body = col(118, 104, 48)
    m.box(0, 0, 0, 11, 4.4, .6, IRON, M, .08)
    m.box(-2.2, 0, .6, 5.6, 3.4, 3.6, body, M, .18)
    m.cyl(.7, 0, 2.4, 1.6, 3.6, STEEL, M, 22, axis="x")
    for i in range(7):
        m.cyl(1.0 + i * .5, 0, 2.4, 1.72, .14, IRON, M, 22, axis="x")
    m.box(4.8, 0, .6, 1, 2.6, 4.6, col(74, 82, 78), M, .1)
    m.box(4.8, -1.36, 3.2, .8, .06, 1.4, BLACK, M)
    for i in range(3):
        m.cyl(4.55 + i * .25, -1.42, 4.2, .09, .05, (col(210, 60, 40), col(220, 170, 50), col(80, 200, 100))[i], "Neon", 8, axis="y")
    for i in range(5):
        m.box(-4.4 + i * .95, -1.74, 1.2, .6, .1, 2.3, BLACK, M, .02)
    for x in (-3.8, -2.6, -1.4):
        m.cyl(x, 0, 4.2, .34, .7, IRON, M, 10)
    m.tube([(-3.8, .4, 4.6), (-3.8, .4, 6.2), (-3.8, 2.6, 7), (-3.8, 2.6, 11.6)], .4, RUST, M, 10)
    m.cyl(-4.95, 0, 2.4, .9, .3, IRON, M, 20, axis="x")
    return m


@kit
def breaker():
    m = Mesh(30)
    m.box(0, -.35, 2.2, 2.4, .7, 3.6, col(96, 104, 98), M, .06)
    m.push(-1.2, -.7, 2.2, rz=-72)
    m.box(1.15, 0, .05, 2.3, .08, 3.5, col(110, 118, 110), M, .03)
    m.pop()
    m.box(0, -.72, 2.4, 2.1, .04, 3.2, BLACK, M)
    for r in range(4):
        for c in range(2):
            m.box(-.5 + c, -.78, 2.6 + r * .72, .7, .12, .45, IRON, P, .03)
            m.box(-.5 + c + (.15 if (r + c) % 2 else -.15), -.88, 2.72 + r * .72, .18, .14, .2, BONE, P, .02)
    m.tube([(.6, -.35, 5.8), (.6, -.35, 9), (.6, -.2, 11.8)], .14, STEEL, M, 7)
    return m


@kit
def fusebox():
    m = Mesh(31)
    m.box(0, -.4, 2.0, 3.2, .8, 4.2, col(70, 78, 74), M, .08)
    m.box(0, -.84, 2.3, 2.7, .06, 3.6, BLACK, M)
    for x in (-.7, .7):
        for z in (3.0, 5.0):
            m.box(x, -.95, z, .6, .2, .22, BRASS, M, .03)
    m.box(0, -1.0, 2.45, .5, .3, .35, RED, P, .06)
    m.box(0, -.9, 5.55, 2.0, .04, .3, col(220, 180, 50), P)
    return m


@kit
def pipes():
    """a run of pipes under the ceiling, 10 long, origin at the ceiling"""
    m = Mesh(32)
    for y, z, r, c, t in ((-.9, -.9, .42, RUST, M), (.1, -.7, .26, STEEL, M), (.8, -.8, .2, col(120, 40, 34), M)):
        m.cyl(-5, y, z, r, 10, c, t, 12, axis="x", caps=False)
        for x in (-3.4, 1.6):
            m.cyl(x, y, z, r + .1, .3, tuple(q * .8 for q in c), t, 12, axis="x")
    for x in (-3, 3):
        m.box(x, 0, -.4, .14, 2.6, .1, IRON, M)
        m.box(x, -1.2, -.4, .1, .1, .4, IRON, M)
        m.box(x, 1.2, -.4, .1, .1, .4, IRON, M)
    return m


@kit
def duct():
    m = Mesh(33)
    m.box(0, 0, -2, 10, 2.4, 1.6, STEEL, M, .05)
    for x in (-4.9, -1.6, 1.7, 4.9):
        m.box(x, 0, -2.08, .2, 2.6, 1.76, tuple(q * .8 for q in STEEL), M, .03)
    m.box(0, 0, -2.06, 1.6, 1.4, .08, BLACK, M)
    return m


@kit
def table():
    m = Mesh(34)
    m.box(0, 0, 2.5, 5, 3, .18, col(150, 148, 134), P, .06)
    m.box(0, 0, 2.42, 4.7, 2.7, .1, STEEL, M)
    for x in (-2.2, 2.2):
        for y in (-1.2, 1.2):
            m.tube([(x, y, 0), (x * .92, y * .92, 2.45)], .08, STEEL, M, 7)
    return m


@kit
def sofa():
    m = Mesh(35)
    c = col(88, 52, 40)
    m.box(0, 0, .3, 6.4, 2.6, .9, c, "Leather", .14)
    for x in (-1.45, 1.45):
        m.box(x, -.15, 1.15, 2.8, 2.2, .62, tuple(q * 1.12 for q in c), "Leather", .2)
    m.push(0, 1.05, 1.1, rx=-9)
    m.box(0, 0, 0, 6.2, .7, 2.2, c, "Leather", .22)
    m.pop()
    for x in (-3.1, 3.1):
        m.box(x, 0, .3, .7, 2.6, 2.2, c, "Leather", .22)
    for x in (-2.8, 2.8):
        m.box(x, 0, 0, .3, 2, .3, WALNUT, W)
    return m


@kit
def counter():
    m = Mesh(36)
    m.box(0, 0, 0, 8, 2.3, 3, col(116, 126, 112), W, .04)
    m.box(0, 0, 3, 8.2, 2.5, .22, col(70, 72, 70), "Granite", .06)
    for i in range(4):
        m.box(-3 + i * 2, -1.18, .35, 1.8, .08, 2.4, col(136, 146, 130), W, .04)
        m.box(-2.4 + i * 2, -1.28, 2.2, .1, .1, .45, BRASS, M)
    m.box(2, 0, 3.05, 2, 1.5, .2, STEEL, M, .05)
    m.box(2, 0, 3.22, 1.7, 1.2, .04, IRON, M)
    m.tube([(2, .8, 3.2), (2, .8, 4.1), (2, .2, 4.2), (2, .1, 3.9)], .07, STEEL, M, 7)
    m.box(-2.6, .2, 3.22, 1.2, 1.1, 1.4, BLACK, P, .08)
    m.lathe(-2.6, -.15, [(.3, 3.5), (.36, 3.7), (.3, 4.1)], col(60, 44, 32), "Glass", 12)
    for i in range(3):
        m.lathe(-.6 + i * .4, .3 * (i % 2), [(.13, 3.22), (.15, 3.6)], (RED, BONE, NAVY)[i], P, 10)
    return m


@kit
def vending():
    m = Mesh(37)
    c = col(150, 44, 38)
    m.box(0, 0, 0, 3.2, 2.6, 7, c, M, .1)
    m.box(-.4, -1.34, 2.0, 2.1, .08, 4.6, col(28, 40, 46), "Glass", .03)
    for r in range(4):
        for i in range(4):
            if m.rng.random() < .75:
                m.cyl(-1.15 + i * .5, -1.28, 2.3 + r * 1.1, .17, .5, [col(200, 160, 50), col(70, 120, 170), col(180, 180, 170), col(70, 140, 80)][(r + i) % 4], P, 8)
    m.box(1.1, -1.36, 3.4, .6, .08, 1.8, BLACK, P, .03)
    m.box(0, -1.34, .5, 2.3, .1, .8, BLACK, M, .03)
    m.box(-.4, -1.33, 6.62, 2.1, .06, .24, col(240, 226, 190), "Neon")
    return m


@kit
def recorder():
    """reel tape recorder on a small table: the save point"""
    m = Mesh(38)
    m.box(0, 0, 2.3, 3.2, 2, .18, WALNUT, W, .06)
    for x in (-1.35, 1.35):
        for y in (-.75, .75):
            m.box(x, y, 0, .2, .2, 2.3, WALNUT, W, taper=.8)
    m.box(0, 0, .8, 2.8, 1.5, .1, WALNUT, W)
    m.push(0, .1, 2.48, rx=16)
    m.box(0, 0, 0, 2.2, 1.5, .5, col(120, 116, 104), M, .08)
    for x in (-.55, .55):
        m.cyl(x, .15, .5, .46, .05, col(60, 40, 28), P, 20)
        m.cyl(x, .15, .54, .16, .06, STEEL, M, 12)
        for a in range(3):
            m.push(x, .15, .55, rz=a * 120)
            m.box(.28, 0, 0, .3, .09, .03, STEEL, M)
            m.pop()
    for i in range(5):
        m.box(-.6 + i * .3, -.52, .5, .22, .2, .1, (RED if i == 0 else BONE), P, .03)
    m.box(.75, -.5, .5, .3, .24, .03, col(255, 190, 80), "Neon")
    m.pop()
    m.tube([(-1.2, .5, 2.5), (-1.3, .2, 3.2), (-1.0, -.4, 3.5)], .04, IRON, M, 6)
    m.cyl(-1.0, -.55, 3.42, .1, .3, BLACK, M, 8, axis="y")
    return m


@kit
def trunk():
    """storage chest of the safe rooms"""
    m = Mesh(39)
    c = col(66, 84, 78)
    m.box(0, 0, 0, 4.2, 2.3, 1.7, c, M, .06)
    m.cyl(-2.1, 0, 1.7, 1.13, 4.2, c, M, 9, axis="x")
    for x in (-1.6, 0, 1.6):
        m.cyl(x - .12, 0, 1.7, 1.2, .24, BRASS, M, 9, axis="x")
        m.box(x, 0, 0, .24, 2.42, 1.7, BRASS, M)
    m.box(0, -1.24, 1.3, .6, .14, .7, BRASS, M, .04)
    return m


@kit
def console():
    """emergency dispatch desk with a sloped board of lamps"""
    m = Mesh(40)
    c = col(96, 104, 92)
    m.prism([(-1.5, 0), (1.5, 0), (1.5, 4.6), (.7, 4.6), (.2, 3.0), (-1.5, 2.6)], -3.2, 3.2, c, M)
    for r in range(4):
        for i in range(12):
            on = m.rng.random()
            k = col(230, 70, 50) if on < .22 else col(230, 180, 70) if on < .4 else col(60, 56, 48)
            m.push(.28 + r * .1, -2.7 + i * .49, 3.2 + r * .33)
            m.box(0, 0, 0, .14, .3, .2, k, "Neon" if on < .4 else P)
            m.pop()
    for i in range(9):
        m.box(-.7, -2.4 + i * .6, 2.8, .5, .34, .1, BONE if i % 3 else RED, P, .03)
    m.tube([(-.2, 1.8, 2.9), (-.3, 1.8, 3.9), (-.9, 1.7, 4.2)], .04, BLACK, M, 6)
    return m


@kit
def server():
    m = Mesh(41)
    m.box(0, 0, 0, 2.4, 2.6, 7.4, BLACK, M, .06)
    for i in range(11):
        m.box(0, -1.33, .5 + i * .6, 2.05, .06, .48, col(44, 48, 52), M, .02)
        for k in range(3):
            if m.rng.random() < .5:
                m.box(-.8 + k * .18, -1.38, .7 + i * .6, .08, .02, .08, col(80, 230, 120) if m.rng.random() < .7 else col(240, 80, 50), "Neon")
    return m


@kit
def papers():
    m = Mesh(42)
    sheets(m, 0, 0, 0.01, 16, 2.2)
    return m


@kit
def debris():
    """fallen plaster, bricks and laths"""
    m = Mesh(43)
    for i in range(26):
        a, d = m.rng.uniform(0, math.tau), abs(m.rng.gauss(0, 1.5))
        s = m.rng.uniform(.15, .7) * (1.5 - min(d, 3) / 3)
        m.rubble(math.cos(a) * d, math.sin(a) * d, s * .25, s, *((col(170, 160, 138), "Plaster") if i % 3 else (col(128, 70, 52), "Brick")))
    for i in range(6):
        m.push(m.rng.uniform(-2, 2), m.rng.uniform(-2, 2), .2, rx=m.rng.uniform(-12, 12), ry=m.rng.uniform(-12, 12), rz=m.rng.uniform(0, 180))
        m.box(0, 0, 0, m.rng.uniform(1.6, 3.6), .22, .1, OAK, W)
        m.pop()
    return m


@kit
def tiles_fallen():
    m = Mesh(44)
    for i in range(7):
        m.push(m.rng.uniform(-2.6, 2.6), m.rng.uniform(-2.6, 2.6), .06 + i * .05, rx=m.rng.uniform(-7, 7), ry=m.rng.uniform(-7, 7), rz=m.rng.uniform(0, 90))
        m.box(0, 0, 0, 1.9, 1.9, .1, col(176, 172, 156), "Plaster")
        m.pop()
    for i in range(3):
        x = m.rng.uniform(-2, 2)
        m.tube([(x, 0, .1), (x + .7, .8, .4), (x + 1.5, .9, .1)], .04, BLACK, P, 5)
    return m


@kit
def planks():
    """boards nailed over an opening 5 wide, facing -Y"""
    m = Mesh(45)
    for i in range(6):
        m.push(m.rng.uniform(-.2, .2), -.12 - .04 * (i % 2), .7 + i * 1.25, ry=m.rng.uniform(-9, 9))
        m.box(0, 0, 0, m.rng.uniform(5.4, 6.4), .16, .85, vary(m, PALE, .75, 1.1), W, .02)
        for x in (-2.5, 2.5):
            m.cyl(x, -.14, .42, .06, .06, IRON, M, 6, axis="y")
        m.pop()
    return m


@kit
def window():
    """tall window for an opening 5 x 8, sill at 0"""
    m = Mesh(46)
    for x in (-2.4, 2.4):
        m.box(x, 0, 0, .3, .5, 8, CREAM, W, .03)
    for z, sz in ((0, .3), (7.7, .3), (4.6, .2)):
        m.box(0, 0, z, 5, .44, sz, CREAM, W, .03)
    for x in (-.8, .8):
        m.box(x, 0, .3, .13, .24, 7.4, CREAM, W)
    for z in (2.4, 6.2):
        m.box(0, 0, z, 4.6, .22, .12, CREAM, W)
    m.box(0, -.35, -.18, 5.8, 1.0, .2, CREAM, "Marble", .05)
    m.box(0, .02, .3, 4.6, .05, 7.4, col(70, 96, 112), "Glass")
    return m


@kit
def column():
    m = Mesh(47)
    m.box(0, 0, 0, 3, 3, .8, col(74, 80, 74), "Marble", .08)
    m.lathe(0, 0, [(1.35, .8), (1.4, 1.0), (1.2, 1.3), (1.12, 1.6), (1.0, 17.6), (1.1, 17.8), (1.3, 18.3), (1.35, 18.6)], col(186, 178, 156), "Marble", 20)
    m.box(0, 0, 18.6, 3, 3, .7, col(196, 188, 164), "Plaster", .08)
    m.box(0, 0, 19.3, 3.6, 3.6, .5, col(196, 188, 164), "Plaster", .08)
    m.box(0, 0, 19.8, 3, 3, 2.2, col(196, 188, 164), "Plaster")
    return m


@kit
def railing():
    """5 long, 3.4 high"""
    m = Mesh(48)
    m.box(0, 0, 3.2, 5, .34, .22, WALNUT, W, .07)
    m.box(0, 0, .2, 5, .2, .14, IRON, M)
    for i in range(9):
        m.cyl(-2.2 + i * .55, 0, 0, .06, 3.2, IRON, M, 6)
    return m


@kit
def patrol_car():
    """wrecked patrol car, original design, nose to -Y"""
    m = Mesh(49)
    c, w = col(36, 44, 60), col(186, 186, 178)
    m.push(rz=90)
    m.prism([(-7.6, 1.1), (7.4, 1.1), (7.8, 2.1), (7.4, 3.25), (-7.4, 3.3), (-7.8, 2.2)], -2.9, 2.9, c, M)
    m.prism([(-5.0, 3.25), (3.8, 3.25), (1.7, 5.2), (-2.8, 5.3)], -2.45, 2.45, col(24, 32, 36), "Glass")
    m.box(-.6, 0, 5.2, 4.6, 4.7, .22, w, M, .08)
    for x, dx in ((-3.9, 1.05), (2.75, -1.05), (-.5, 0)):
        for s in (-1, 1):
            m.tube([(x - dx, s * 2.5, 3.25), (x + dx, s * 2.35, 5.3)], .13, w, M, 6)
    m.box(-.5, 0, 2.0, 5.4, 5.94, 1.2, w, M, .06)
    for x in (-4.7, 4.7):
        for s in (-1, 1):
            m.cyl(x, s * 2.95 - (.9 if s > 0 else 0), 1.15, 1.15, .9, BLACK, P, 18, axis="y")
            m.cyl(x, s * 3.0 - (.04 if s > 0 else 0), 1.15, .6, .05, STEEL, M, 12, axis="y")
    m.box(-.6, 0, 5.42, .8, 4.2, .36, BLACK, P, .08)
    m.box(-.6, -1.2, 5.45, .7, 1.6, .5, col(190, 40, 36), "Glass", .1)
    m.box(-.6, 1.2, 5.45, .7, 1.6, .5, col(40, 80, 190), "Glass", .1)
    m.box(7.7, 0, 1.2, .5, 5.8, .7, STEEL, M, .1)
    m.box(-7.8, 0, 1.2, .5, 5.8, .7, STEEL, M, .1)
    for s in (-2.1, 2.1):
        m.box(7.62, s, 2.3, .2, 1.1, .5, col(210, 206, 180), "Glass", .05)
        m.box(-7.62, s, 2.3, .2, 1.1, .45, RED, "Glass", .05)
    m.pop()
    return m


@kit
def street_lamp():
    m = Mesh(50)
    m.lathe(0, 0, [(.6, 0), (.6, .5), (.32, 1.1), (.2, 1.4), (.15, 15.6)], IRON, M, 12)
    m.tube([(0, 0, 15.4), (0, -.8, 16.8), (0, -2.6, 17.1)], .13, IRON, M, 8)
    m.box(0, -3.1, 16.7, .8, 2, .36, IRON, M, .1)
    m.box(0, -3.1, 16.62, .6, 1.6, .1, col(255, 208, 140), "Neon")
    return m


@kit
def fence():
    """iron fence, 10 long"""
    m = Mesh(51)
    m.box(-5, 0, 0, 1.2, 1.2, 6.6, col(120, 74, 58), "Brick")
    m.box(-5, 0, 6.6, 1.5, 1.5, .4, col(150, 144, 130), C, .08)
    for z in (.8, 5):
        m.box(0, 0, z, 9.4, .16, .2, IRON, M)
    for i in range(13):
        x = -4.1 + i * .7
        m.box(x, 0, .3, .12, .12, 5.6, IRON, M)
        m.lathe(x, 0, [(.02, 5.9), (.13, 6.05), (.01, 6.5)], IRON, M, 5)
    return m


@kit
def gate_steel():
    """roll-down steel gate, 9 wide, 9 high, origin at the foot"""
    m = Mesh(52)
    for i in range(15):
        m.box(0, 0, i * .6, 9, .24, .56, col(118, 122, 120) if i % 5 else col(160, 130, 50), M, .05)
    for x in (-4.6, 4.6):
        m.box(x, 0, 0, .4, .7, 9.4, IRON, M, .04)
    m.box(0, 0, 9, 9.6, 1.3, 1.2, IRON, M, .08)
    return m


@kit
def bin():
    m = Mesh(53)
    m.lathe(0, 0, [(.55, 0), (.7, 1.7), (.74, 1.75)], STEEL, M, 14)
    for i in range(5):
        m.rubble(m.rng.uniform(-.3, .3), m.rng.uniform(-.3, .3), 1.7, .4, PAPER, P)
    return m


@kit
def plant_dead():
    m = Mesh(54)
    m.lathe(0, 0, [(.7, 0), (.95, 1.5), (1.05, 1.6), (.95, 1.62)], col(128, 78, 56), C, 14)
    for i in range(9):
        a = i / 9 * math.tau + m.rng.uniform(-.3, .3)
        r, h = m.rng.uniform(.8, 1.7), m.rng.uniform(1.0, 2.8)
        m.tube([(0, 0, 1.5), (math.cos(a) * r * .5, math.sin(a) * r * .5, 1.6 + h), (math.cos(a) * r, math.sin(a) * r, 1.5 + h * .6)], .05, col(94, 78, 46), W, 4)
    return m


@kit
def stairs():
    """16 down over 25.6 along -X from the origin (top edge), 8.6 wide"""
    m = Mesh(55)
    for i in range(16):
        m.box(-.8 - i * 1.6, 0, -1 - i, 1.7, 8.6, 1, col(134, 130, 118), C, .05)
        m.box(-.12 - i * 1.6, 0, -.05 - i, .2, 8.6, .07, BRASS, M)
        m.box(-.8 - i * 1.6, 0, -2.4 - i, 1.7, 8.6, 1.5, col(120, 116, 106), C)
    for s in (-4.5, 4.5):
        m.tube([(.6, s, 3.1), (-25.6, s, -12.9)], .12, WALNUT, W, 8)
        for i in range(0, 17, 2):
            m.cyl(-i * 1.55 - .3, s, -i * .97 - .6, .06, 3.6, IRON, M, 6)
    return m


@kit
def crate():
    m = Mesh(56)
    m.box(0, 0, .1, 2.8, 2.8, 2.6, PALE, W)
    for x in (-1.3, 1.3):
        for y in (-1.3, 1.3):
            m.box(x, y, 0, .34, .34, 2.8, OAK, W, .03)
    for z in (.05, 2.45):
        for s in (-1.42, 1.42):
            m.box(0, s, z, 2.9, .14, .36, OAK, W, .03)
            m.box(s, 0, z, .14, 2.9, .36, OAK, W, .03)
    return m


@kit
def barrel():
    m = Mesh(57)
    c = col(60, 84, 92)
    m.lathe(0, 0, [(1.0, 0), (1.05, .1), (1.05, 1.1), (1.12, 1.18), (1.05, 1.26), (1.05, 2.3), (1.12, 2.38), (1.05, 2.46), (1.05, 3.4), (1.0, 3.5)], c, M, 18)
    return m


@kit
def cables():
    """loose cables from the ceiling"""
    m = Mesh(58)
    for i in range(4):
        x, l = -1 + i * .6, m.rng.uniform(2, 5)
        m.tube([(x, 0, 0), (x + .2, .3, -l * .5), (x - .1, .1, -l)], .05, (BLACK, RED, BLACK, col(40, 60, 90))[i], P, 5)
    return m


@kit
def gun_rack():
    m = Mesh(59)
    m.box(0, -.3, .6, 6, .6, 6.6, OLIVE, M, .05)
    m.box(0, -.65, 1.4, 5.6, .5, .3, WALNUT, W, .05)
    m.box(0, -.65, 5, 5.6, .5, .3, WALNUT, W, .05)
    for x in (-2, -.7):
        m.box(x, -.72, 1.7, .22, .3, 1.5, WALNUT, W, .06)
        m.cyl(x, -.72, 3.0, .07, 3.2, BLACK, M, 8)
    return m


@kit
def whiteboard():
    m = Mesh(60)
    m.box(0, -.08, 3, 7, .16, 4, STEEL, M, .03)
    m.box(0, -.18, 3.15, 6.7, .02, 3.7, col(206, 210, 204), P)
    for i in range(9):
        z = 6.3 - i * .34
        m.box(-1.9 + m.rng.uniform(0, .5), -.2, z, m.rng.uniform(1.2, 2.6), .01, .05, NAVY if i % 4 else RED, P)
    m.cyl(1.7, -.2, 5, .8, .01, RED, P, 20, axis="y")
    m.cyl(1.7, -.215, 5, .72, .012, col(206, 210, 204), P, 20, axis="y")
    return m


@kit
def stain():
    """old dried pool on the floor"""
    m = Mesh(61)
    dark = col(46, 14, 12)
    for cx, cy, r in ((0, 0, 1.7), (1.5, .8, .8), (-1.3, 1.1, .6), (-1.1, -1.3, .45), (2.4, 1.5, .3)):
        pts = []
        for i in range(18):
            a = i / 18 * math.tau
            k = r * m.rng.uniform(.8, 1.12)
            pts.append((cx + math.cos(a) * k, cy + math.sin(a) * k * .8, .02 + r * .004))
        m.face(pts, dark, P)
    return m


@kit
def drag():
    """drag marks, 9 long along X"""
    m = Mesh(62)
    dark = col(58, 20, 16)
    for off in (-.45, .5):
        y, pts = off, []
        for i in range(13):
            y += m.rng.uniform(-.14, .14)
            pts.append((-4.5 + i * .75, y, m.rng.uniform(.12, .42) * (1 - i / 16)))
        for a, b in zip(pts, pts[1:]):
            m.face([(a[0], a[1] - a[2], .025), (b[0], b[1] - b[2], .025), (b[0], b[1] + b[2], .025), (a[0], a[1] + a[2], .025)], dark, P)
    return m


@kit
def tape():
    """barrier tape across a door, 5 wide, facing -Y"""
    m = Mesh(63)
    for z0, z1 in ((2.4, 4.6), (4.9, 3.1)):
        n = 12
        for i in range(n):
            a, b = i / n, (i + 1) / n
            c = col(196, 158, 44) if i % 2 else BLACK
            f = lambda t: (-2.6 + 5.2 * t, -.1, z0 + (z1 - z0) * t - math.sin(t * math.pi) * .3)
            p, q = f(a), f(b)
            m.face([(p[0], p[1], p[2]), (q[0], q[1], q[2]), (q[0], q[1], q[2] + .3), (p[0], p[1], p[2] + .3)], c, P)
            m.face([(p[0], p[1] + .02, p[2] + .3), (q[0], q[1] + .02, q[2] + .3), (q[0], q[1] + .02, q[2]), (p[0], p[1] + .02, p[2])], c, P)
    return m


# things to take -------------------------------------------------------------------------------------------------------
@kit
def item_paper():
    m = Mesh(70)
    m.push(0, 0, .01, rz=14)
    m.box(0, 0, 0, .72, .96, .015, PAPER, P)
    for i in range(8):
        m.box(-.05 + (i % 3) * .02, .32 - i * .085, .016, .5 - (i % 3) * .07, .018, .003, col(60, 58, 54), P)
    m.pop()
    m.push(.12, -.08, .0, rz=-9)
    m.box(0, 0, 0, .72, .96, .012, tuple(q * .9 for q in PAPER), P)
    m.pop()
    return m


@kit
def item_fuse2():
    m = Mesh(71)
    m.cyl(-.55, 0, .2, .2, 1.1, col(206, 200, 184), P, n=16, axis="x")
    for x in (-.72, .42):
        m.cyl(x, 0, .2, .235, .3, BRASS, M, n=16, axis="x")
    for x in (-.95, .72):
        m.box(x, 0, .17, .3, .1, .06, BRASS, M)
    m.box(0, 0, .39, .6, .16, .015, RED, P)
    return m


@kit
def item_armorykey():
    m = Mesh(72)
    ring = [(math.cos(a / 14 * math.tau) * .22, math.sin(a / 14 * math.tau) * .22, .06) for a in range(15)]
    m.tube(ring, .025, STEEL, M)
    for i, a in enumerate((-30, 5, 48)):
        m.push(.22, 0, .03 + i * .02, rz=a)
        m.cyl(0, 0, .02, .035, .52, BRASS if i == 1 else STEEL, M, n=8, axis="x")
        m.box(.46, -.07, 0, .1, .12, .04, BRASS if i == 1 else STEEL, M)
        m.pop()
    m.box(-.36, .05, .01, .42, .26, .05, RED, P, .02)
    return m


@kit
def item_shotgun():
    """fictional pump gun lying on its side, 3.6 long"""
    m = Mesh(73)
    m.cyl(-.3, .1, .12, .055, 2.2, IRON, M, n=12, axis="x")
    m.cyl(-.3, -.03, .12, .05, 1.7, IRON, M, n=12, axis="x")
    m.box(.65, -.03, .02, .7, .22, .2, WALNUT, W, .04)
    m.box(-.62, .03, .03, .72, .3, .18, IRON, M, .03)
    m.push(-.95, 0, .03, rz=9)
    m.box(-.72, -.08, 0, 1.3, .32, .17, WALNUT, W, .05)
    m.box(-1.4, -.09, 0, .08, .36, .18, BLACK, P)
    m.pop()
    return m


@kit
def item_med():
    m = Mesh(74)
    m.box(0, 0, 0, .95, .62, .42, col(196, 200, 192), P, .06)
    m.box(0, -.315, .13, .34, .01, .1, RED, P)
    m.box(0, -.315, .02 + .06, .1, .01, .22, RED, P)
    m.box(0, 0, .42, .3, .08, .07, IRON, M)
    m.cyl(.7, .1, 0, .2, .26, BONE, F, n=14)
    return m


@kit
def item_ammo():
    m = Mesh(75)
    m.box(0, 0, 0, .8, .5, .4, OLIVE, M, .03)
    m.box(0, -.26, .12, .5, .01, .16, col(206, 190, 120), P)
    for i in range(5):
        m.cyl(.62 + (i % 2) * .14, -.2 + i * .11, 0, .045, .2, BRASS, M, n=8)
    return m


@kit
def riot_shield():
    """held in front of the body, the outside looks to +Y; origin = the grip in the middle"""
    m = Mesh(76)
    n = 7
    for i in range(n):
        a = (i - (n - 1) / 2) * 7
        m.push(math.sin(math.radians(a)) * 5.2, math.cos(math.radians(a)) * 5.2 - 5.2, 0, rz=-a)
        shade = (.92, 1.06, .97, 1.0, 1.08, .94, 1.02)[i]
        m.box(0, 0, -2.5, .66, .13, 3.35, tuple(q * shade for q in col(58, 64, 72)), M)
        m.box(0, 0, 1.55, .66, .13, .85, tuple(q * shade for q in col(58, 64, 72)), M)
        m.box(0, 0, .85, .66, .07, .7, col(120, 140, 146), "Glass")
        m.box(0, .02, -2.62, .68, .2, .16, BLACK, P)
        m.box(0, .02, 2.36, .68, .2, .16, BLACK, P)
        m.pop()
    for x in (-2.2, 2.2):
        m.push(x, -.45, 0, rz=-x * 11)
        m.box(0, 0, -2.6, .16, .2, 5.1, BLACK, P)
        m.pop()
    # dents, dried stains and days scratched into the paint
    for i in range(9):
        m.push(m.rng.uniform(-1.6, 1.6), .075 - m.rng.uniform(0, .12), m.rng.uniform(-2.2, .4), rx=-90)
        m.cyl(0, 0, 0, m.rng.uniform(.08, .2), .03, col(38, 40, 44), M, n=8)
        m.pop()
    for i in range(11):
        m.box(-1.1 + i * .17, .09, -.55, .035, .02, .5, col(176, 178, 180), M)
    for i in range(6):
        m.box(m.rng.uniform(-1, 1), .085, m.rng.uniform(-2, -1), .1, .02, m.rng.uniform(.4, 1.1), col(66, 18, 16), P)
    m.tube([(-.5, -.35, 0), (0, -.6, 0), (.5, -.35, 0)], .07, IRON, M)
    return m


@kit
def riot_helmet():
    """sits on a head 1.2 wide; the visor looks to +Y"""
    m = Mesh(77)
    m.lathe(0, 0, [(.98, -.35), (1.02, 0), (.98, .4), (.8, .8), (.45, 1.04), (0, 1.12)], col(40, 46, 58), P, n=20)
    for i in range(7):
        a = -54 + i * 18
        m.push(math.sin(math.radians(a)) * 1.07, math.cos(math.radians(a)) * 1.07, -.62, rz=-a)
        m.box(0, 0, 0, .36, .05, .92, col(96, 110, 116), "Glass")
        m.box(0, .01, .9, .37, .08, .1, BLACK, P)
        m.pop()
    m.box(.2, 1.12, -.3, .02, .02, .5, col(200, 204, 206), P)
    m.box(-.15, 1.12, -.1, .02, .02, .35, col(200, 204, 206), P)
    m.cyl(-1.02, 0, .15, .17, .14, IRON, M, n=12, axis="x")
    m.cyl(.92, 0, .15, .17, .14, IRON, M, n=12, axis="x")
    return m
