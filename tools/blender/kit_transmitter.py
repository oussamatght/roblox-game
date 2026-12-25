"""Reusable kit of the radio station on the mountain (chapter 3). Same rules as kit_station.py: origin = middle of the foot, wall
pieces face -Y. All designs are original."""
import math
from meshlib import Mesh, col
from kit_station import kit, vary, W, M, P, C, BRASS, IRON, STEEL, RED, BLACK, PAPER, BONE, RUST, WALNUT, OAK, CREAM

ENAMEL, DARK = col(92, 112, 108), col(48, 58, 58)
GLOW, HOT, METER, REDN = col(255, 150, 60), col(255, 196, 120), col(255, 226, 160), col(255, 46, 34)
GLASS, COPPER, OLIVE = col(120, 140, 138), col(166, 96, 58), col(88, 92, 66)


def valve(m, x, y, z, s=1.0):
    """a transmitting valve: glass bulb, glowing heart, copper cooler"""
    m.cyl(x, y, z, .42 * s, .5 * s, COPPER, M, 14)
    for i in range(4):
        m.cyl(x, y, z + (.06 + i * .12) * s, .5 * s, .05 * s, COPPER, M, 14)
    m.cyl(x, y, z + .5 * s, .16 * s, 1.15 * s, GLOW, "Neon", 10)
    for i in range(4):
        a = math.radians(45 + i * 90)
        m.cyl(x + math.cos(a) * .25 * s, y + math.sin(a) * .25 * s, z + .5 * s, .025 * s, 1.3 * s, STEEL, M, 5)
    m.lathe(x, y, [(.36 * s, z + .5 * s), (.44 * s, z + .8 * s), (.44 * s, z + 1.5 * s), (.3 * s, z + 1.95 * s), (.1 * s, z + 2.1 * s), (.05 * s, z + 2.3 * s)], GLASS, "Glass", 16)


def meter(m, x, y, z, r=.26, lit=True):
    """round instrument facing -Y"""
    m.cyl(x, y - .09, z, r, .09, IRON, M, 18, axis="y")
    m.cyl(x, y - .1, z, r * .82, .015, METER if lit else col(150, 146, 126), "Neon" if lit else P, 18, axis="y")
    a = m.rng.uniform(-.9, .9)
    m.tube([(x, y - .125, z - r * .4), (x + math.sin(a) * r * .75, y - .125, z - r * .4 + math.cos(a) * r * .9)], .014, BLACK, P, 4)


@kit
def valve_rack():
    """one cabinet of the transmitter: valves behind a grille, meters above, 6 wide, 9.4 high"""
    m = Mesh(201)
    for x in (-2.8, 2.8):
        m.box(x, 0, 0, .4, 3.0, 9.4, ENAMEL, M, .06)
    m.box(0, 1.3, 0, 5.4, .3, 9.4, DARK, M)
    m.box(0, 0, 0, 5.4, 2.8, .9, ENAMEL, M, .05)
    m.box(0, 0, 8.9, 6.1, 3.1, .5, ENAMEL, M, .08)
    m.box(0, -.1, 3.5, 5.3, 2.6, .25, DARK, M)
    m.box(0, -1.3, 6.4, 5.3, .3, 2.5, ENAMEL, M, .05)
    for i, x in enumerate((-1.7, 0, 1.7)):
        valve(m, x, 0, .95, 1.15)
        valve(m, x, 0, 3.78, 1.1)
        meter(m, x, -1.45, 8.2, .36)
        m.cyl(x, -1.62, 7.1, .2, .17, BLACK, P, 12, axis="y")
        m.box(x, -1.66, 7.12, .05, .05, .2, BONE, P)
        for k in (-.4, .4):
            m.cyl(x + k, -1.5, 6.65, .06, .05, col(90, 230, 120) if (i + k) > .5 else REDN, "Neon", 8, axis="y")
    for i in range(11):  # bars in front of the high voltage
        m.cyl(-2.5 + i * .5, -1.35, .9, .035, 5.5, STEEL, M, 5)
    for z in (.95, 3.6, 6.3):
        m.box(0, -1.35, z, 5.3, .12, .12, STEEL, M)
    m.prism([(-.32, 4.45), (.32, 4.45), (0, 5.05)], -1.46, -1.42, col(236, 196, 60), P)
    m.tube([(.06, -1.48, 4.95), (-.07, -1.48, 4.74), (.07, -1.48, 4.74), (-.04, -1.48, 4.52)], .025, BLACK, P, 4)
    for x in (-1.4, 1.4):
        m.tube([(x, .4, 9.3), (x, .5, 10.4), (x + .3, 1.2, 11.2), (x + .3, 1.4, 12)], .16, COPPER, M, 8)
    return m


@kit
def big_valve():
    """the heart of the transmitter, 7.5 high, in a wire cage"""
    m = Mesh(202)
    m.cyl(0, 0, 0, 2.3, .7, C and col(104, 104, 98), C, 28)
    m.cyl(0, 0, .7, 1.9, .25, STEEL, M, 28)
    valve(m, 0, 0, .95, 2.7)
    for i in range(12):
        a = i / 12 * math.tau
        m.tube([(math.cos(a) * 1.85, math.sin(a) * 1.85, .9), (math.cos(a) * 1.85, math.sin(a) * 1.85, 6.6), (math.cos(a) * .9, math.sin(a) * .9, 7.7)], .04, STEEL, M, 5)
    for z, r in ((2.6, 1.85), (4.6, 1.85), (6.6, 1.85), (7.7, .9)):
        m.tube([(math.cos(k / 24 * math.tau) * r, math.sin(k / 24 * math.tau) * r, z) for k in range(25)], .05, STEEL, M, 5)
    for i in range(3):
        a = i / 3 * math.tau + .4
        m.tube([(math.cos(a) * 2.1, math.sin(a) * 2.1, .8), (math.cos(a) * 2.9, math.sin(a) * 2.9, .5), (math.cos(a) * 4.2, math.sin(a) * 4.2, .1)], .16, BLACK, P, 7)
    return m


@kit
def mix_desk():
    """broadcast desk, 9 wide; the operator sits at -Y"""
    m = Mesh(203)
    for x in (-4.1, 0, 4.1):
        m.box(x, .3, 0, .4, 2.6, 2.5, WALNUT, W, .05)
    m.prism([(-1.5, 2.45), (1.7, 2.45), (1.7, 4.3), (1.1, 4.4), (.35, 3.1), (-1.5, 2.8)], -4.5, 4.5, DARK, M) if False else None
    m.push(rz=90)
    m.prism([(-1.4, 2.45), (1.7, 2.45), (1.7, 4.3), (1.15, 4.4), (.35, 3.1), (-1.4, 2.8)], -4.5, 4.5, DARK, M)
    m.pop()
    for s in (-1, 1):
        m.box(s * 4.6, .15, 2.35, .25, 3.4, 2.15, WALNUT, W, .06)
    slope = lambda y: 2.82 + (y + 1.4) * .16
    for i in range(18):
        x = -4.1 + i * .48
        m.box(x, -.55, slope(-.55) - .02, .05, 1.0, .03, BLACK, P)
        y = -.95 + m.rng.random() * .8
        m.box(x, y, slope(y), .2, .13, .12, BONE if i % 6 else RED, P, .02)
        m.cyl(x, .1, slope(.1), .08, .12, STEEL, M, 9)
        m.cyl(x, .28, slope(.28), .035, .05, col(90, 230, 120) if m.rng.random() < .3 else col(70, 40, 36), "Neon" if m.rng.random() < .3 else P, 7)
    m.push(0, .72, 3.72, rx=-32)
    for i in range(6):
        meter(m, -3.5 + i * 1.4, 0, 0, .34, i not in (1, 4))
    m.pop()
    m.tube([(3.6, 1.2, 4.35), (3.6, .9, 5.3), (3.1, .1, 5.5), (2.7, -.5, 5.1)], .05, STEEL, M, 6)
    m.push(2.62, -.62, 4.98, rx=48)
    m.lathe(0, 0, [(.05, -.34), (.17, -.3), (.19, 0), (.17, .2), (.05, .26)], IRON, M, 14)
    m.pop()
    return m


@kit
def tape_shelf():
    """steel shelf full of boxed recordings and bare reels, 6 wide, 8 high"""
    m = Mesh(204)
    for x in (-2.95, 2.95):
        for y in (-.7, .7):
            m.box(x, y, 0, .14, .14, 8, IRON, M)
    r = m.rng
    for z in (.2, 2.1, 4.0, 5.9):
        m.box(0, 0, z, 5.9, 1.6, .1, IRON, M)
        x = -2.75
        while x < 2.5:
            if r.random() < .14:
                m.push(x + .75, .1, z + .85, rx=82)
                reel(m, .72)
                m.pop()
                x += 1.6
                continue
            w = r.uniform(.13, .2)
            c = r.choice((col(150, 120, 82), col(92, 60, 48), col(66, 80, 84), col(160, 148, 118), col(110, 40, 34)))
            h = 1.5
            tilt = r.uniform(5, 14) if r.random() < .06 else 0
            m.push(x + w / 2, -.05, z + .1, ry=tilt)
            m.box(0, 0, 0, w, 1.4, h, vary(m, c, .7, 1.1), "Cardboard")
            m.box(0, -.71, .8, w * .7, .02, .45, PAPER, P)
            m.pop()
            x += w + .015 + (.2 if tilt else 0)
    return m


def reel(m, r, c=STEEL):
    """a tape reel lying in x, y"""
    m.cyl(0, 0, .03, r * .92, .12, col(58, 40, 32), P, 22)
    for z in (0, .15):
        for i in range(3):
            a = i / 3 * math.tau
            m.push(rz=math.degrees(a))
            m.box(r * .5, 0, z, r * .8, r * .42, .02, c, M)
            m.pop()
        m.tube([(math.cos(k / 22 * math.tau) * r, math.sin(k / 22 * math.tau) * r, z + .01) for k in range(23)], .025, c, M, 4)
    m.cyl(0, 0, -.02, r * .24, .24, c, M, 12)


@kit
def tape_deck():
    """studio tape machine, upright, the reels face -Y"""
    m = Mesh(205)
    m.box(0, .2, 0, 3.6, 2.0, 3.2, ENAMEL, M, .08)
    m.box(0, -.84, .4, 3.0, .06, 2.4, DARK, M, .02)
    m.push(0, .1, 3.2, rx=-14)
    m.box(0, .3, 0, 3.6, .9, 3.4, col(128, 132, 124), M, .08)
    for x in (-.86, .86):
        m.push(x, -.16, 2.1, rx=90)
        reel(m, .78)
        m.pop()
    m.box(0, -.2, .5, 1.3, .2, .6, DARK, M, .05)
    m.tube([(-1.6, -.26, 1.9), (-.7, -.3, .8), (.7, -.3, .8), (1.6, -.26, 1.9)], .02, col(58, 40, 32), P, 4)
    for x in (-1.3, 1.3):
        meter(m, x, -.15, .6, .25)
    m.pop()
    for i in range(5):
        m.box(-.8 + i * .4, -.8, 3.2, .26, .2, .12, RED if i == 4 else BONE, P, .03)
    return m


@kit
def mic_boom():
    """floor stand with a large studio microphone at mouth height"""
    m = Mesh(206)
    m.cyl(0, 0, 0, .8, .16, BLACK, M, 22)
    m.cyl(0, 0, .16, .07, 4.4, STEEL, M, 9)
    m.tube([(.9, 0, 4.0), (0, 0, 4.55), (-1.3, 0, 4.9)], .06, STEEL, M, 7)
    m.cyl(.95, 0, 3.82, .2, .4, BLACK, M, 12)
    m.lathe(-1.5, 0, [(.1, 4.0), (.24, 4.1), (.25, 4.42), (.27, 4.46), (.27, 4.52), (.25, 4.56), (.25, 5.0), (.18, 5.18), (.04, 5.24)], STEEL, M, 18)
    for i in range(9):
        m.tube([(-1.5 + math.cos(k / 14 * math.tau) * .262, math.sin(k / 14 * math.tau) * .262, 4.62 + i * .045) for k in range(15)], .012, IRON, M, 4)
    m.tube([(-1.5, 0, 4.0), (-1.3, .2, 3.2), (-.3, .2, 2.0), (-.1, .1, .5), (-.6, .8, .06), (-1.6, 2.2, .05)], .04, BLACK, P, 6)
    return m


@kit
def foam_wall():
    """sound-dead wedges, 6 x 6 on the wall, starts 1.2 above the floor"""
    m = Mesh(207)
    m.box(0, -.06, 1.2, 6.1, .12, 6.1, WALNUT, W)
    for i in range(4):
        for j in range(4):
            x, z = -2.25 + i * 1.5, 1.95 + j * 1.5
            c = vary(m, col(62, 60, 64), .8, 1.12)
            m.push(x, -.12, z, ry=90 * ((i + j) % 2))
            for k in range(3):
                q = -.5 + k * .5
                a, b, d = (-.74, 0, q - .25), (.74, 0, q - .25), (.74, 0, q + .25)
                e, f, g = (-.74, 0, q + .25), (-.74, -.62, q), (.74, -.62, q)
                m.face([a, b, g, f], tuple(v * .8 for v in c), P)
                m.face([f, g, d, e], c, P)
                m.face([a, f, e], c, P)
                m.face([b, d, g], c, P)
            m.pop()
    return m


@kit
def on_air():
    """red lamp over the studio door: a microphone in a box, no words"""
    m = Mesh(208)
    m.box(0, -.25, 0, 2.6, .5, 1.2, IRON, M, .08)
    m.box(0, -.53, .14, 2.3, .06, .92, REDN, "Neon", .02)
    m.box(0, -.58, .5, .26, .04, .44, BLACK, P, .1)
    m.tube([(-.25, -.58, .62), (-.24, -.58, .44), (0, -.58, .34), (.24, -.58, .44), (.25, -.58, .62)], .03, BLACK, P, 5)
    m.box(0, -.58, .22, .06, .04, .14, BLACK, P)
    for s in (-1, 1):
        for i in range(2):
            r = .5 + i * .22
            m.tube([(s * (r + .1 * math.cos(a)), -.58, .62 + r * .5 * math.sin(a)) for a in (-.9, -.45, 0, .45, .9)], .03, BLACK, P, 5)
    return m


@kit
def booth_glass():
    """window between booth and studio, 9 wide, looks lit from the other side"""
    m = Mesh(209)
    m.box(0, -.12, 3.0, 9.2, .3, .35, WALNUT, W, .05)
    m.box(0, -.12, 6.85, 9.2, .3, .35, WALNUT, W, .05)
    for x in (-4.45, 0, 4.45):
        m.box(x, -.12, 3.3, .3, .3, 3.6, WALNUT, W, .05)
    m.box(0, -.04, 3.3, 8.7, .06, 3.6, col(70, 92, 96), "Glass")
    return m


@kit
def horn_mast():
    """loudspeaker mast of the yard, 11 high, four horns, switch box at the foot (looks to -Y)"""
    m = Mesh(210)
    m.box(0, 0, 0, 2.2, 2.2, .7, col(116, 114, 106), C, .1)
    m.cyl(0, 0, .7, .24, 10, IRON, M, 12, r2=.17)
    for i in range(4):
        m.push(0, 0, 9.4 + (i % 2) * 1.1, rz=i * 90 + 20)
        m.push(0, -.3, 0, rx=84)
        m.lathe(0, 0, [(.14, 0), (.16, .5), (.26, .9), (.5, 1.3), (.95, 1.65), (1.02, 1.68)], vary(m, OLIVE, .85, 1.05), M, 20)
        m.lathe(0, 0, [(.98, 1.67), (.5, 1.36), (.2, .9), (.05, .85)], BLACK, M, 20)
        m.pop()
        m.box(0, .1, -.3, .5, .8, .6, IRON, M, .08)
        m.pop()
    m.box(0, -.55, 2.6, 1.7, .8, 2.3, ENAMEL, M, .07)
    m.box(0, -.98, 2.8, 1.35, .06, 1.9, DARK, M, .02)
    m.tube([(.95, -.6, 3.4), (1.25, -.75, 3.5), (1.3, -.8, 4.4)], .08, RED, M, 7)
    m.lathe(1.3, -.8, [(.05, 4.35), (.15, 4.45), (.15, 4.65), (.05, 4.75)], RED, P, 9)
    meter(m, -.25, -1.0, 4.2, .28)
    for i in range(3):
        m.box(0, -1.02, 3.0 + i * .22, 1.0, .03, .08, BLACK, P)
    m.tube([(-.5, -.5, 2.6), (-.5, -.6, 1.2), (-.9, -1.0, .1), (-2.4, -1.8, .06)], .1, BLACK, P, 6)
    return m


@kit
def dish():
    """relay dish on a frame, 8 across, tilted up"""
    m = Mesh(211)
    for s in (-1, 1):
        m.tube([(s * 2.2, 1.6, 0), (s * .8, .4, 4.2)], .15, STEEL, M, 7)
        m.tube([(s * 2.2, -1.4, 0), (s * .8, .2, 4.2)], .15, STEEL, M, 7)
        m.tube([(s * 2.2, 1.6, .3), (s * 2.2, -1.4, .3)], .1, STEEL, M, 6)
    m.box(0, .3, 4.0, 1.9, .9, .9, IRON, M, .1)
    m.push(0, -.2, 5.0, rx=62)
    prof = [(.3, 0), (1.3, .14), (2.3, .46), (3.2, .95), (3.95, 1.55)]
    m.lathe(0, 0, prof, col(158, 160, 152), M, 30)
    m.lathe(0, 0, [(r - .04, z + .06) for r, z in reversed(prof)], col(126, 128, 122), M, 30)
    m.tube([(math.cos(k / 30 * math.tau) * 3.96, math.sin(k / 30 * math.tau) * 3.96, 1.58) for k in range(31)], .07, STEEL, M, 5)
    for i in range(3):
        a = i / 3 * math.tau
        m.tube([(math.cos(a) * 3.0, math.sin(a) * 3.0, .9), (0, 0, 3.3)], .05, STEEL, M, 5)
    m.cyl(0, 0, 3.0, .32, .6, RED, M, 14)
    m.pop()
    return m


@kit
def tuner():
    """tuning stand: handwheel and a lit window for the number (the game writes it there)"""
    m = Mesh(212)
    m.box(0, 0, 0, 2.6, 1.8, .4, IRON, M, .08)
    m.box(0, .1, .4, 2.0, 1.3, 3.0, ENAMEL, M, .1)
    m.push(0, -.12, 3.4, rx=-24)
    m.box(0, .3, 0, 2.5, 1.1, 2.0, ENAMEL, M, .12)
    m.box(0, -.28, .55, 1.5, .08, 1.2, IRON, M, .04)
    m.box(0, -.31, .66, 1.26, .06, .98, col(40, 34, 24), P)
    for s in (-1, 1):
        m.cyl(s * 1.0, -.28, 1.7, .07, .06, GLOW, "Neon", 9, axis="y")
    m.pop()
    m.push(0, -.62, 2.3, rx=90)
    m.tube([(math.cos(k / 26 * math.tau) * .85, math.sin(k / 26 * math.tau) * .85, .3) for k in range(27)], .085, BLACK, P, 7)
    for i in range(3):
        a = i / 3 * math.tau
        m.tube([(0, 0, .26), (math.cos(a) * .85, math.sin(a) * .85, .3)], .06, STEEL, M, 6)
    m.cyl(0, 0, -.1, .16, .5, BRASS, M, 12)
    m.cyl(.85, 0, .3, .07, .42, BRASS, M, 9)
    m.pop()
    m.tube([(0, .7, 2.6), (0, 1.3, 2.0), (0, 1.6, .3), (0, 2.6, .08)], .13, BLACK, P, 7)
    return m


@kit
def diesel():
    """generator set, 11 long, the crank goes in at -X"""
    m = Mesh(213)
    m.box(0, 0, 0, 11.4, 3.8, .7, col(96, 96, 90), C, .08)
    y = col(142, 108, 50)
    m.box(-1.8, 0, .7, 6.2, 2.4, 2.3, vary(m, y, .8, .9), M, .12)
    m.box(-1.8, 0, 3.0, 6.0, 1.6, .8, vary(m, y, .9, 1), M, .1)
    for i in range(6):
        x = -4.3 + i
        m.cyl(x, 0, 3.8, .3, .35, IRON, M, 10)
        m.tube([(x, -.8, 3.4), (x, -1.4, 3.5), (x, -1.5, 4.4)], .13, RUST, M, 7)
        m.tube([(x + .25, .7, 3.7), (x + .25, 1.35, 3.2), (x + .25, 1.3, 2.4)], .06, COPPER, M, 6)
    m.cyl(-4.6, -1.5, 4.5, .28, 6.0, RUST, M, 12, axis="x")
    m.tube([(1.3, -1.5, 4.5), (2.0, -1.5, 5.0), (2.1, -1.5, 7), (2.1, -1.5, 12)], .28, RUST, M, 10)
    m.cyl(1.4, 0, 2.1, 1.35, .5, IRON, M, 26, axis="x")
    m.cyl(1.9, 0, 2.1, 1.25, 3.2, DARK, M, 26, axis="x")
    for i in range(12):
        a = i / 12 * math.tau
        m.box(3.5, math.cos(a) * 1.25, 2.1 + math.sin(a) * 1.25 - .06, 2.8, .12, .12, DARK, M)
    m.cyl(-5.4, 0, 1.5, .55, .5, IRON, M, 18, axis="x")
    m.cyl(-5.7, 0, 1.5, .14, .35, STEEL, M, 10, axis="x")
    m.box(3.6, -1.55, 3.3, 1.9, .5, 1.7, ENAMEL, M, .07)
    for x in (3.1, 4.1):
        meter(m, x, -1.8, 4.3, .3)
    m.cyl(3.6, -1.9, 3.65, .1, .1, REDN, "Neon", 9, axis="y")
    m.box(0, 1.55, .72, 4.0, .5, .9, RED, M, .08)
    return m


@kit
def cable_car():
    """cabin of the mountain railway; the open door looks to -Y; hangs from its rope"""
    m = Mesh(214)
    w, r = col(176, 168, 146), col(136, 44, 36)
    m.box(0, 0, .5, 9.4, 6.0, .4, DARK, M, .1)
    m.box(0, 0, .9, 9.0, 5.6, .08, OAK, W)
    for x in (-4.5, 4.5):
        for y in (-2.8, 2.8):
            m.box(x, y, .9, .4, .4, 6.6, r, M, .06)
        m.box(x, 0, .9, .3, 5.3, 2.1, r, M, .05)
        m.box(x, 0, 3.0, .16, 5.2, .2, STEEL, M)
        m.box(x, 0, 3.2, .1, 5.2, 3.6, col(64, 84, 88), "Glass")
    m.box(0, 2.8, .9, 8.7, .3, 2.1, r, M, .05)
    m.box(0, 2.8, 3.2, 8.7, .1, 3.6, col(64, 84, 88), "Glass")
    for s in (-1, 1):
        m.box(s * 3.3, -2.8, .9, 2.2, .3, 2.1, r, M, .05)
        m.box(s * 3.3, -2.8, 3.2, 2.2, .1, 3.6, col(64, 84, 88), "Glass")
        m.box(s * 2.2, -2.8, .9, .16, .34, 5.9, STEEL, M)
    m.box(0, 0, 7.0, 9.8, 6.4, .5, w, M, .16)
    m.box(0, 0, 7.5, 8.4, 5.0, .4, w, M, .16)
    m.box(0, 1.9, 2.1, 7.6, 1.0, .25, OAK, W, .05)
    m.box(0, 2.45, 2.3, 7.6, .16, 1.2, OAK, W, .04)
    m.cyl(0, 0, 6.86, .5, .14, col(255, 220, 160), "Neon", 16)
    for x in (-1.6, 1.6):
        m.tube([(x, 0, 7.8), (x * .5, 0, 10.4), (x * .4, 0, 11.6)], .2, IRON, M, 9)
        m.cyl(x * 1.1, -.2, 12.0, .6, .4, IRON, M, 18, axis="y")
    m.box(0, 0, 11.4, 4.4, .5, .5, IRON, M, .08)
    m.cyl(-10, 0, 11.5, .11, 20, col(40, 40, 42), M, 8, axis="x")
    m.box(0, -3.0, 5.0, 1.6, .06, 1.0, BRASS, M, .02) if False else None
    return m


@kit
def bullwheel():
    """the wheel that moves the rope, lying, with its motor"""
    m = Mesh(215)
    m.box(0, 0, 0, 3.0, 3.0, 1.2, col(104, 102, 96), C, .1)
    m.cyl(0, 0, 1.2, .5, 2.6, IRON, M, 16)
    m.tube([(math.cos(k / 34 * math.tau) * 3.2, math.sin(k / 34 * math.tau) * 3.2, 3.2) for k in range(35)], .3, RED, M, 9)
    m.tube([(math.cos(k / 34 * math.tau) * 3.5, math.sin(k / 34 * math.tau) * 3.5, 3.2) for k in range(35)], .1, col(40, 40, 42), M, 6)
    for i in range(6):
        a = i / 6 * math.tau
        m.tube([(0, 0, 3.2), (math.cos(a) * 3.1, math.sin(a) * 3.1, 3.2)], .17, RED, M, 7)
    m.cyl(0, 0, 2.8, .8, .8, IRON, M, 18)
    m.box(3.3, 2.6, 0, 1.8, 2.8, 1.7, ENAMEL, M, .15)
    return m


@kit
def guy_anchor():
    """concrete block that holds the ropes of the mast"""
    m = Mesh(216)
    m.box(0, 0, 0, 3.4, 4.6, 2.1, col(120, 118, 110), C, .2, .8)
    for x in (-.6, 0, .6):
        m.tube([(x, 1.2, 1.9), (x, .4, 2.7), (x, -.4, 3.4)], .12, STEEL, M, 7)
        m.cyl(x, .2, 2.5, .16, .5, RUST, M, 9)
    return m


@kit
def rock():
    m = Mesh(217)
    for x, y, s in ((0, 0, 5.2), (3.6, 1.2, 3.4), (-3.4, 1.0, 3.8), (1.4, -2.4, 2.4), (-1.9, -2.2, 2.0)):
        m.rubble(x, y, s * .22, s, vary(m, col(92, 94, 98), .75, 1.1), "Slate")
    return m


@kit
def fir():
    """a dark fir with snow on it, 17 high"""
    m = Mesh(218)
    m.cyl(0, 0, 0, .5, 4, col(62, 48, 40), W, 9, r2=.4)
    r = m.rng
    for i in range(7):
        z, w = 2.4 + i * 2.0, 4.5 - i * .56
        n = 11
        top = (r.uniform(-.1, .1), r.uniform(-.1, .1), z + 3.2)
        ring = [(math.cos(k / n * math.tau + i) * w * r.uniform(.72, 1.1), math.sin(k / n * math.tau + i) * w * r.uniform(.72, 1.1), z - r.uniform(0, .8)) for k in range(n)]
        for k in range(n):
            a, b = ring[k], ring[(k + 1) % n]
            mid = tuple((p + q) / 2 * .8 + t * .2 for p, q, t in zip(a, b, (0, 0, z + 1.2)))
            g = vary(m, col(34, 48, 40), .7, 1.15)
            snow = vary(m, col(150, 160, 168), .8, 1.05) if r.random() < .4 else g
            m.face([a, mid, top], g, "Grass")
            m.face([mid, b, top], snow, "Snow" if snow is not g else "Grass")
            m.face([top, mid, a], tuple(q * .4 for q in g), "Grass")
            m.face([top, b, mid], tuple(q * .4 for q in g), "Grass")
    return m


@kit
def plaque():
    """brass board of the station's frequencies (the paper beside it can be read)"""
    m = Mesh(219)
    m.box(0, -.08, 3.6, 5.0, .16, 3.4, WALNUT, W, .06)
    m.box(0, -.18, 3.85, 4.5, .06, 2.9, BRASS, M, .03)
    for i in range(5):
        z = 6.2 - i * .5
        m.box(-1.3, -.22, z, 1.2, .02, .16, col(70, 50, 28), M)
        m.box(.8, -.22, z, 2.2, .02, .16, col(70, 50, 28), M)
    m.tube([(-2.0, -.23, 3.97), (-1.6, -.23, 4.05)], .02, RED, P, 4)
    m.box(.3, -.22, 4.72, 3.6, .03, .05, col(130, 30, 24), P)  # somebody has struck one line out
    return m


@kit
def cable_drum():
    m = Mesh(220)
    for y in (-1.2, 1.05):
        m.cyl(0, y, 2.1, 2.1, .16, OAK, W, 22, axis="y")
    m.cyl(0, -1.05, 2.1, 1.35, 2.1, BLACK, P, 22, axis="y")
    for i in range(8):
        m.tube([(math.cos(k / 22 * math.tau) * 1.4, -.9 + i * .26, 2.1 + math.sin(k / 22 * math.tau) * 1.4) for k in range(23)], .13, col(34, 34, 36), P, 5)
    m.tube([(1.4, .8, 1.9), (2.0, .9, .3), (3.4, .4, .12), (4.6, 1.2, .1)], .13, col(34, 34, 36), P, 6)
    return m


@kit
def tool_bench():
    """workbench with a vice and tools on a board, 8 wide, stands on a wall"""
    m = Mesh(221)
    m.box(0, -1.2, 2.8, 8.0, 2.4, .35, OAK, W, .05)
    for x in (-3.7, 3.7):
        for y in (-.3, -2.1):
            m.box(x, y, 0, .35, .35, 2.8, OAK, W, .04)
    m.box(0, -1.2, .7, 7.6, 1.9, .15, OAK, W)
    m.box(0, -.1, 4.0, 7.6, .16, 3.4, WALNUT, W, .04)
    m.box(-2.9, -1.9, 3.15, .9, 1.0, .4, DARK, M, .06)
    m.box(-2.9, -2.3, 3.5, .9, .24, .5, DARK, M, .05)
    m.box(-2.9, -1.7, 3.5, .9, .24, .5, DARK, M, .05)
    m.cyl(-2.9, -3.0, 3.45, .06, 1.0, STEEL, M, 8, axis="y")
    r = m.rng
    for i in range(9):  # spanners
        x, l = -3.2 + i * .42, 1.0 + i * .11
        m.box(x, -.22, 6.8 - l, .1, .05, l, STEEL, M)
        for z in (6.8, 6.75 - l):
            m.cyl(x, -.25, z, .12, .06, STEEL, M, 8, axis="y")
    for x, a in ((1.0, 0), (1.9, 0)):  # hammer, saw
        m.box(x, -.24, 5.0, .12, .1, 1.5, OAK, W)
        m.box(x, -.26, 6.4, .6 if x < 1.5 else .2, .16, .26, IRON, M, .03)
    m.box(3.1, -1.4, 3.15, 1.3, .7, .6, RED, M, .06)
    m.box(3.1, -1.4, 3.75, .8, .1, .16, STEEL, M)
    m.push(.6, -1.5, 3.15, rz=20)
    m.box(0, 0, 0, 1.6, 1.1, .08, PAPER, P)
    m.pop()
    m.cyl(1.6, -1.8, 3.15, .16, .5, COPPER, M, 10)
    return m


@kit
def mast_model():
    """model of the mast under glass, for the entrance hall"""
    m = Mesh(222)
    m.box(0, 0, 0, 3.6, 3.6, 2.4, WALNUT, W, .08)
    m.box(0, 0, 2.4, 3.2, 3.2, .12, col(84, 92, 70), "Grass")
    lattice(m, 0, 0, 2.5, 5.0, .3, 12, .02, RED)
    for i in range(3):
        a = i / 3 * math.tau
        for h in (4.2, 6.0):
            m.tube([(0, 0, h), (math.cos(a) * 1.4, math.sin(a) * 1.4, 2.55)], .008, STEEL, M, 3)
    m.box(.7, -.9, 2.5, 1.0, .6, .3, col(150, 146, 130), P)
    for x in (-1.6, 1.6):
        for y in (-1.6, 1.6):
            m.box(x, y, 2.4, .1, .1, 5.6, BRASS, M)
    m.box(0, 0, 8.0, 3.4, 3.4, .14, WALNUT, W, .04)
    for x, y, sx, sy in ((0, -1.6, 3.1, .03), (0, 1.6, 3.1, .03), (-1.6, 0, .03, 3.1), (1.6, 0, .03, 3.1)):
        m.box(x, y, 2.5, sx, sy, 5.5, col(150, 170, 170), "Glass")
    return m


def lattice(m, x, y, z, h, r, n, t, c, white=None):
    """three-sided mast of tubes, n sections"""
    leg = [(x + math.cos(i / 3 * math.tau + .5) * r, y + math.sin(i / 3 * math.tau + .5) * r) for i in range(3)]
    d = h / n
    for k in range(n):
        q = white if white and (k // 2) % 2 else c
        for i in range(3):
            a, b = leg[i], leg[(i + 1) % 3]
            m.tube([(*a, z + k * d), (*a, z + (k + 1) * d)], t, q, M, 6)
            m.tube([(*(a if k % 2 else b), z + k * d), (*(b if k % 2 else a), z + (k + 1) * d)], t * .6, q, M, 4)
            m.tube([(*a, z + k * d), (*b, z + k * d)], t * .6, q, M, 4)


@kit
def wall_speaker():
    m = Mesh(223)
    m.box(0, -.7, 0, 2.0, 1.4, 3.0, WALNUT, W, .08)
    m.box(0, -1.42, .15, 1.7, .05, 2.7, BLACK, P)
    for z, r in ((1.05, .7), (2.35, .34)):
        m.push(0, -1.45, z, rx=90)
        m.lathe(0, 0, [(r, 0), (r, .06), (r * .85, .07), (r * .3, -.05), (r * .05, 0)], IRON, P, 22)
        m.pop()
    return m


# things to find ------------------------------------------------------------------------------------------------------
@kit
def item_crank():
    """starting crank of the diesel, lying"""
    m = Mesh(230)
    m.cyl(-.9, 0, .12, .1, .9, STEEL, M, 10, axis="x")
    m.tube([(0, 0, .12), (.12, .5, .12), (.12, .85, .12)], .1, STEEL, M, 8)
    m.cyl(.12, .85, .14, .13, .75, OAK, W, 11, axis="x")
    m.cyl(-1.0, 0, .12, .15, .3, IRON, M, 8, axis="x")
    return m


@kit
def item_lmg():
    """fictional squad machine gun on its side, 4.4 long"""
    m = Mesh(231)
    g = col(66, 70, 58)
    m.box(0, 0, .04, 1.6, .42, .28, IRON, M, .05)
    m.cyl(.8, .06, .18, .06, 1.7, IRON, M, 10, axis="x")
    m.cyl(2.45, .06, .18, .09, .26, BLACK, M, 10, axis="x")
    m.box(1.15, .02, .05, .9, .3, .26, g, P, .05)
    m.push(-.8, 0, .04, rz=5)
    m.box(-.65, -.08, 0, 1.2, .42, .24, g, P, .06)
    m.pop()
    m.box(.05, -.55, .02, .85, .7, .5, OLIVE, M, .08)  # belt box
    m.push(-.5, -.36, .06, rz=-14)
    m.box(0, 0, 0, .22, .5, .2, g, P, .05)
    m.pop()
    m.box(.1, .3, .1, .9, .1, .16, BLACK, M, .03)
    for s in (0, .2):
        m.tube([(1.7, .06, .2), (1.2, -.5 - s, .1), (1.0, -.8 - s, .05)], .035, STEEL, M, 5)
    return m
