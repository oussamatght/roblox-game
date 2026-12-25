"""blender -b --factory-startup -P tools/blender/build_level.py -- Station <out folder> [--fast]
Builds a level from levels/<name>.py: room shells + kit pieces, bakes soft shadows (ambient occlusion) and grime into the
vertex colours, writes <out>/<name>.glb, <name>.fbx, <name>.blend and raw.pkl (read by pack_level.py for Roblox)."""
import sys, os, math, pickle, importlib, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HERE, os.path.join(HERE, "levels")]
import bpy
from mathutils import Vector, noise, Matrix
from meshlib import Mesh, col
from kit_station import KIT

argv = sys.argv[sys.argv.index("--") + 1:]
NAME, OUT = argv[0], argv[1]
FAST = "--fast" in argv
L = importlib.import_module(NAME.lower())
os.makedirs(OUT, exist_ok=True)
t0 = time.time()
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
sc.render.engine = "CYCLES"
sc.cycles.samples = 12 if FAST else 48
sc.cycles.device = "CPU"
sc.world = bpy.data.worlds.new("W")
sc.world.light_settings.distance = 9
shell_c, kit_c, prop_c = (bpy.data.collections.new(n) for n in ("Shell", "Kit", "Level"))
for c in (shell_c, kit_c, prop_c):
    sc.collection.children.link(c)
colliders = []  # x, y, z (centre), sx, sy, sz, turn, tilt, material


def solid(x0, y0, z0, x1, y1, z1, mat="Concrete", turn=0, tilt=0):
    colliders.append(((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2, abs(x1 - x0), abs(y1 - y0), abs(z1 - z0), turn, tilt, mat))


def openings(axis, c, lo, hi, z, h):
    """(a0, z0, a1, z1) of the holes in the wall with coordinate c, relative to lo and z"""
    out = []
    for d in L.DOORS:
        if d[1] == axis and abs(d[2] - c) < .7 and lo < d[3] < hi and abs(d[4] - z) < 1:
            out.append((d[3] - d[5] / 2 - lo, 0, d[3] + d[5] / 2 - lo, d[6], "door"))
    for w in L.WINDOWS:
        if w[0] == axis and abs(w[1] - c) < .7 and lo < w[2] < hi and z <= w[3] < z + h:
            out.append((w[2] - w[4] / 2 - lo, w[3] - z, w[2] + w[4] / 2 - lo, w[3] + w[5] - z, "window"))
    return sorted(out)


def grime(seed, base=.86):
    def f(u, v):
        n = noise.noise(Vector((u * .11, v * .16, seed))) * .26 + noise.noise(Vector((u * .55, v * .07, seed + 9))) * .22
        return min(1.12, max(.4, base + n + min(v, 5) * .02))
    return f


def room(name, r):
    x0, y0, x1, y1, z, h, style = r
    (fm, fc, fc2), (lw, lc), (um, uc), (cm, cc), trim = L.STYLES[style]
    m, seed = Mesh(hash(name) % 1000), sum(map(ord, name))
    w, d = x1 - x0, y1 - y0
    fh, ch = L.HOLES.get((name, "floor")), L.HOLES.get((name, "ceil"))
    rel = lambda q: [(q[0] - x0, q[1] - y0, q[2] - x0, q[3] - y0)] if q else []
    # floor and ceiling
    n = lambda u, v: .84 + noise.noise(Vector((u * .13, v * .13, seed))) * .22 + noise.noise(Vector((u * .8, v * .8, seed))) * .07
    if fc2:
        k = 4 if style == "lobby" else 3
        for i in range(math.ceil(w / k)):
            for j in range(math.ceil(d / k)):
                u0, v0, u1, v1 = i * k, j * k, min(w, i * k + k), min(d, j * k + k)
                if fh and u0 >= fh[0] - x0 and u1 <= fh[2] - x0 and v0 >= fh[1] - y0 and v1 <= fh[3] - y0:
                    continue
                m.panel((x0 + u0, y0 + v0, z), (1, 0, 0), (0, 1, 0), u1 - u0, v1 - v0, fc if (i + j) % 2 else fc2, fm, 2.1,
                        [(a[0] - u0, a[1] - v0, a[2] - u0, a[3] - v0) for a in rel(fh)], lambda u, v, a=u0, b=v0: n(u + a, v + b))
    else:
        m.panel((x0, y0, z), (1, 0, 0), (0, 1, 0), w, d, fc, fm, 2.4, rel(fh), n)
    m.panel((x0, y1, z + h), (1, 0, 0), (0, -1, 0), w, d, cc, cm, 3.4, [(a[0], d - a[3], a[2], d - a[1]) for a in rel(ch)], n)
    if fh:  # the edge of the opening in the floor
        a, b, c, e = fh
        for o, u, l in (((a, b, z), (1, 0, 0), c - a), ((c, e, z), (-1, 0, 0), c - a), ((a, e, z), (0, -1, 0), e - b), ((c, b, z), (0, 1, 0), e - b)):
            m.panel(o, u, (0, 0, -1), l, 4, cc, "Concrete", 3)  # faces into the opening
    if fh:
        a, b, c, e = fh
        for q in ((x0, y0, x1, b), (x0, e, x1, y1), (x0, b, a, e), (c, b, x1, e)):
            solid(q[0], q[1], z - 1, q[2], q[3], z, fm)
    else:
        solid(x0, y0, z - 1, x1, y1, z, fm)
    if ch:
        a, b, c, e = ch
        for q in ((x0, y0, x1, b), (x0, e, x1, y1), (x0, b, a, e), (c, b, x1, e)):
            solid(q[0], q[1], z + h, q[2], q[3], z + h + 1)
    else:
        solid(x0, y0, z + h, x1, y1, z + h + 1)
    low = 4.2 if style != "lobby" else 6
    sides = ((("y", y0 - .5, x0, x1), (x1, y0), (-1, 0), 0), (("y", y1 + .5, x0, x1), (x0, y1), (1, 0), 180),
             (("x", x0 - .5, y0, y1), (x0, y0), (0, 1), -90), (("x", x1 + .5, y0, y1), (x1, y1), (0, -1), 90))
    for si, ((axis, c, lo, hi), o, u, _) in enumerate(sides):
        ln = hi - lo
        ops = openings(axis, c, lo, hi, z, h)
        flip = u[0] < 0 or u[1] < 0
        hs = [((ln - b if flip else a), v0, (ln - a if flip else b), v1, k) for a, v0, b, v1, k in ops]
        U, sh = (u[0], u[1], 0), grime(seed + si)
        inward = Vector((-u[1], u[0], 0)) * 1.0  # u x z turned into the room
        inward = Vector(U).cross(Vector((0, 0, 1)))
        O = Vector((o[0], o[1], z))
        # wall in two bands; normal must look into the room
        def band(z0, z1, colour, mat, cell, off=0.0, f=sh):
            m.panel(O + Vector((0, 0, z0)) + inward * off, U, (0, 0, 1), ln, z1 - z0, colour, mat, cell,
                    [(a, v0 - z0, b, v1 - z0) for a, v0, b, v1, _ in hs if v1 > z0 and v0 < z1], f)
        mat = {"wood": "Wood", "tile": "CeramicTiles", "paint": um}[lw]
        band(0, low, lc, mat, 2.4, 0, lambda q, v: sh(q, v) * .96)
        band(low, h, uc, um, 2.6, 0, lambda q, v: sh(q, v + low))
        # mouldings and panels run between the holes
        m.push(o[0], o[1], z, rz=math.degrees(math.atan2(u[1], u[0])))
        s = -1  # the room lies at -y after the turn
        cuts = [0.0] + [q for a in hs if a[4] == "door" for q in (a[0] - .45, a[2] + .45)] + [ln]
        for a, b in zip(cuts[::2], cuts[1::2]):
            if b - a < .3:
                continue
            m.box((a + b) / 2, s * .12, 0, b - a, .24, .75, trim, "Wood" if lw == "wood" else mat, .05)
            if lw == "wood":
                k = max(1, round((b - a) / 3.2))
                for i in range(k):
                    cu = a + (i + .5) * (b - a) / k
                    if not any(q[4] == "window" and q[0] - .6 < cu < q[2] + .6 and q[1] < low for q in hs):
                        m.box(cu, s * .06, 1.15, (b - a) / k - .7, .12, low - 1.75, tuple(q * 1.12 for q in lc), "Wood", .05)
        cuts = [0.0] + [q for a in hs if a[1] < low + .3 for q in (a[0] - .45, a[2] + .45)] + [ln]
        for a, b in zip(cuts[::2], cuts[1::2]):
            if b - a > .3:
                m.box((a + b) / 2, s * .13, low - .14, b - a, .26, .3, trim, "Wood" if lw != "paint" else "Metal", .06)
        if style not in ("store", "base", "machine", "cells"):
            m.box(ln / 2, s * .25, h - .55, ln, .5, .55, tuple(q * .9 for q in cc), "Plaster", .16)
        else:
            for i in range(int(ln // 11) + 1):  # piers
                cu = min(ln - .8, .8 + i * 11)
                if not any(a - 1.4 < cu < b + 1.4 for a, _, b, _, _ in hs):
                    m.box(cu, s * .4, 0, 1.5, .8, h, tuple(q * .95 for q in uc), um, .06)
        for a, v0, b, v1, k in hs:
            if k == "door":
                for x in (a - .22, b + .22):
                    m.box(x, s * .14, 0, .46, .3, v1 + .3, trim, "Wood" if lw == "wood" else "Metal", .05)
                m.box((a + b) / 2, s * .16, v1, b - a + 1.2, .36, .5, trim, "Wood" if lw == "wood" else "Metal", .06)
        m.pop()
        # solid wall behind it
        cuts = [lo] + [lo + q for a in ops if a[4] == "door" for q in (a[0], a[2])] + [hi]
        def wall(a0, a1, z0, z1):
            if a1 - a0 > .02 and z1 - z0 > .02:
                if axis == "x":
                    solid(c - .5, a0, z0, c + .5, a1, z1, um)
                else:
                    solid(a0, c - .5, z0, a1, c + .5, z1, um)
        for a, b in zip(cuts[::2], cuts[1::2]):
            wall(a, b, z, z + h)
        for a in ops:
            if a[4] == "door":
                wall(lo + a[0], lo + a[2], z + a[3], z + h)
    if style in ("base", "machine", "cells"):  # beams
        for i in range(1, int(w // 12) + 1):
            m.box(x0 + i * w / (int(w // 12) + 1), (y0 + y1) / 2, z + h - 1.1, 1.3, d, 1.1, tuple(q * .9 for q in cc), "Concrete", .05)
    return m


def reveals():
    """the inside faces of every opening, one thick"""
    m = Mesh(5)
    for ax, c, at, z0, w, h, bottom in [(d[1], d[2], d[3], d[4], d[5], d[6], False) for d in L.DOORS] + [(q[0], q[1], q[2], q[3], q[4], q[5], True) for q in L.WINDOWS]:
        k = tuple(q * .8 for q in col(150, 144, 124))
        if ax == "y":
            m.push(at, c, z0)
        else:
            m.push(c, at, z0, rz=90)
        m.panel((-w / 2, -.5, 0), (0, 1, 0), (0, 0, 1), 1, h, k, "Plaster", 2.4) 
        m.panel((w / 2, .5, 0), (0, -1, 0), (0, 0, 1), 1, h, k, "Plaster", 2.4)
        m.panel((-w / 2, .5, h), (1, 0, 0), (0, -1, 0), w, 1, k, "Plaster", 2.4)
        m.panel((-w / 2, -.5, .01), (1, 0, 0), (0, 1, 0), w, 1, k, "Concrete", 2.4)
        m.pop()
        if not bottom:
            q = (at - w / 2, c - .5, at + w / 2, c + .5) if ax == "y" else (c - .5, at - w / 2, c + .5, at + w / 2)
            solid(q[0], q[1], z0 - 1, q[2], q[3], z0)
    return m


def ramp(x0, x1, y0, y1, z0, z1):
    """a slope from (x0, z0) up to (x1, z1)"""
    l = math.hypot(x1 - x0, z1 - z0)
    a = math.degrees(math.atan2(z1 - z0, x1 - x0))
    k = math.radians(a)
    colliders.append(((x0 + x1) / 2 + math.sin(k) * .5, (y0 + y1) / 2, (z0 + z1) / 2 - math.cos(k) * .5, l + .4, y1 - y0, 1, 0, a, "Concrete"))


def outside():
    m = Mesh(77)
    road, walk, brick, stone = col(58, 58, 60), col(112, 110, 104), col(112, 62, 50), col(150, 142, 124)
    f = lambda s: (lambda u, v: .84 + noise.noise(Vector((u * .07, v * .07, s))) * .3 + noise.noise(Vector((u * .6, v * .6, s))) * .08)
    m.panel((-130, -130, 0), (1, 0, 0), (0, 1, 0), 260, 56, road, "Asphalt", 5, (), f(1))
    m.panel((-130, -74, .3), (1, 0, 0), (0, 1, 0), 260, 34, walk, "Pavement", 4, (), f(2))
    m.panel((-130, -74, 0), (1, 0, 0), (0, 0, 1), 260, .3, walk, "Concrete", 6)
    for i in range(20):
        m.box(-120 + i * 13, -102, .01, 6, .5, .02, col(160, 156, 140), "Asphalt")
    solid(-130, -130, -1, 130, -74, 0, "Asphalt")
    solid(-130, -74, -1, 130, -40.9, .3, "Pavement")
    # front of the building
    for x0, x1, h in ((-78, -25, 17), (-25, 25, 27), (25, 86, 17)):
        hs = [(w[2] - w[4] / 2 - x0, w[3], w[2] + w[4] / 2 - x0, w[3] + w[5]) for w in L.WINDOWS if w[0] == "y" and w[1] < 0 and x0 < w[2] < x1]
        if x0 == -25:
            hs.append((20.5, 0, 29.5, 9))
        y = -41 if x0 != -25 else -41.6
        m.panel((x0, y, 0), (1, 0, 0), (0, 0, 1), x1 - x0, h, brick, "Brick", 3, hs, grime(x0))
        m.box((x0 + x1) / 2, y - .2, 0, x1 - x0, .7, 2.2, stone, "Limestone", .1) if x0 != -25 else None
        m.box((x0 + x1) / 2, y - .3, h - 1.4, x1 - x0 + .6, 1.4, .9, stone, "Limestone", .15)
        m.box((x0 + x1) / 2, y + .4, h - .5, x1 - x0, 1.6, 1.7, brick, "Brick", .05)
        for q in hs:
            if q[1]:
                m.box(x0 + (q[0] + q[2]) / 2, y - .15, q[3], q[2] - q[0] + 1.4, .5, .9, stone, "Limestone", .08)
        k = max(2, round((x1 - x0) / 12))
        for i in range(k + 1):
            px = x0 + i * (x1 - x0) / k
            if not any(q[0] - .8 < px - x0 < q[2] + .8 for q in hs):
                m.box(px, y - .35, 0, 1.6, .8, h - 1.4, tuple(q * .92 for q in brick), "Brick", .06)
        for sx, turn in ((x0, 1), (x1, -1)):
            if x0 == -25:
                m.panel((sx, y + (0 if turn > 0 else 1) * 0 + (.6 if turn > 0 else 0), 17), (0, -turn, 0), (0, 0, 1), .6, 10, brick, "Brick", 3)
    for i in range(3):  # steps
        m.box(0, -44.4 + i * .9, .3 * i + .02, 16 - i * 1.2, 3.2, .3, stone, "Limestone", .06)
    for x in (-7, 7):
        m.lathe(x, -43.6, [(1.1, .3), (1.1, 1), (.85, 1.3), (.75, 11), (1.1, 11.6), (1.2, 12)], stone, "Limestone", 18)
    m.box(0, -43.4, 12, 17.5, 4.4, 1.5, stone, "Limestone", .15)
    m.prism([(-8.6, 13.5), (8.6, 13.5), (0, 17.5)], -45.4, -41.6, stone, "Limestone")
    m.box(0, -45.75, 12.2, 13, .2, 1.1, col(40, 44, 46), "Metal", .04)
    solid(-8, -46, 0, 8, -41, .62)
    solid(-8, -45, .3, -6, -42.6, 12)
    solid(6, -45, .3, 8, -42.6, 12)
    solid(-78, -42.2, 0, 86, -41, 27, "Brick")
    # dark houses across the road
    r = m.rng
    x = -125
    while x < 120:
        w, h = r.uniform(18, 30), r.uniform(22, 46)
        c = tuple(q * r.uniform(.5, .8) for q in ((brick, col(96, 92, 84), col(84, 72, 60))[r.randrange(3)]))
        m.box(x + w / 2, -142, 0, w - .6, 22, h, c, "Brick", .1)
        m.box(x + w / 2, -131.2, h - 1, w, 1.2, 1.2, tuple(q * .8 for q in c), "Concrete", .1)
        for fx in range(int(w // 5)):
            for fz in range(int(h // 7)):
                lit = r.random() < .035
                m.box(x + 3 + fx * 5, -130.95, 3 + fz * 7, 2.6, .2, 4, col(255, 190, 110) if lit else col(22, 26, 30), "Neon" if lit else "Glass")
        x += w
    solid(-130, -153, 0, 130, -131, 46, "Brick")
    for sx in (-128, 128):  # overturned barriers close the street
        m.box(sx, -88, 0, 3, 90, 12, col(96, 94, 90), "Concrete", .2)
        solid(sx - 1.5, -133, 0, sx + 1.5, -43, 12)
    return m


# build ---------------------------------------------------------------------------------------------------------------------
shells = {n: room(n, r).to_object("Room_" + n, shell_c) for n, r in L.ROOMS.items() if n not in getattr(L, "OPEN", ())}  # OPEN: under the sky, drawn by L.outside
shells["Reveals"] = reveals().to_object("Room_Reveals", shell_c)
for q in L.RAMPS:
    ramp(*q)
for q in L.SOLIDS:
    solid(*q)
shells["Outside"] = (L.outside(solid, grime, noise) if hasattr(L, "outside") else outside()).to_object("Room_Outside", shell_c)
used = sorted({p[0] for p in L.PROPS} | {d[7] for d in L.DOORS} | {"window", "planks"} | set(L.EXTRA))
kit = {}
for k in used:
    kit[k] = KIT[k]().to_object("Kit_" + k, kit_c)
    kit[k].location = (0, 0, -500)


def inst(k, x, y, z, turn):
    o = bpy.data.objects.new(k, kit[k].data)
    o.location, o.rotation_euler = (x, y, z), (0, 0, math.radians(turn))
    prop_c.objects.link(o)
    return o


props = list(L.PROPS)
for i, (ax, c, at, sill, w, h) in enumerate(L.WINDOWS):
    turn = {"y": 180 if c < 0 else 0, "x": 90 if c < 0 else -90}[ax]
    props.append(("window", at if ax == "y" else c, c if ax == "y" else at, sill, turn, False))
    if i % 2 == 0:
        props.append(("planks", (at if ax == "y" else c + .7), (c + (.7 if c < 0 else -.7) if ax == "y" else at), sill - .4, turn, False))
for k, x, y, z, t, s in props:
    inst(k, x, y, z, t)
bpy.context.view_layer.update()


def bake(obs):
    for o in bpy.context.selected_objects:
        o.select_set(False)
    for o in obs:
        me = o.data
        a = me.color_attributes.get("AO") or me.color_attributes.new("AO", "FLOAT_COLOR", "CORNER")
        me.color_attributes.active_color = a
        me.color_attributes.render_color_index = me.color_attributes.active_color_index
        o.select_set(True)
        bpy.context.view_layer.objects.active = o
    bpy.ops.object.bake(type="AO", target="VERTEX_COLORS")


kit_c.hide_render = True
print("geometry %.0fs" % (time.time() - t0), flush=True)
bake(list(shells.values()))
print("shell baked %.0fs" % (time.time() - t0), flush=True)
# kit pieces: each alone over a floor (wall and ceiling pieces without)
kit_c.hide_render, shell_c.hide_render, prop_c.hide_render = False, True, True
bpy.ops.mesh.primitive_plane_add(size=4000, location=(0, 0, -500.02))
plane = bpy.context.object
for i, k in enumerate(used):
    kit[k].location = (i * 60 - 1500, 0, -500)
bpy.context.view_layer.update()
bake([kit[k] for k in used])
bpy.data.objects.remove(plane)
print("kit baked %.0fs" % (time.time() - t0), flush=True)


def read(ob):
    """{material: (positions, normals, colours, triangles)} with shared corners"""
    dg = bpy.context.evaluated_depsgraph_get()
    me = ob.evaluated_get(dg).to_mesh()
    me.calc_loop_triangles()
    base, ao = me.color_attributes["Base"].data, me.color_attributes["AO"].data
    nr = me.corner_normals
    out = {}
    for t in me.loop_triangles:
        mat = me.materials[t.material_index].name
        g = out.setdefault(mat, ([], [], [], [], {}))
        ids = []
        for li, vi in zip(t.loops, t.vertices):
            p, n, b = me.vertices[vi].co, nr[li].vector, base[li].color
            a = 1.0 if mat == "Neon" else .3 + .7 * min(1, ao[li].color[0]) ** 1.25
            c = tuple(min(255, max(0, round(255 * b[i] * a))) for i in range(3))
            key = (round(p.x, 3), round(p.y, 3), round(p.z, 3), round(n.x, 2), round(n.y, 2), round(n.z, 2), c)
            if key not in g[4]:
                g[4][key] = len(g[0])
                g[0].append((p.x, p.y, p.z))
                g[1].append((n.x, n.y, n.z))
                g[2].append(c)
            ids.append(g[4][key])
        if len(set(ids)) == 3:
            g[3].append(tuple(ids))
    ob.evaluated_get(dg).to_mesh_clear()
    return {k: v[:4] for k, v in out.items()}


raw = {"name": NAME, "shell": {k: read(o) for k, o in shells.items()}, "kit": {k: read(kit[k]) for k in used}, "props": props,
       "doors": L.DOORS, "lights": L.LIGHTS, "marks": L.MARKS, "colliders": colliders, "rooms": L.ROOMS}
pickle.dump(raw, open(os.path.join(OUT, "raw.pkl"), "wb"))
tri = lambda d: sum(len(g[3]) for q in d.values() for g in q.values())
print("shell tris", tri(raw["shell"]), "kit tris", tri(raw["kit"]), "pieces", len(used), "instances", len(props), "colliders", len(colliders), "%.0fs" % (time.time() - t0), flush=True)

# show the baked result in Blender's own materials, then save real 3D files
for ob in list(shells.values()) + [kit[k] for k in used]:
    me = ob.data
    b, a = me.color_attributes["Base"].data, me.color_attributes["AO"].data
    for i in range(len(b)):
        k = .3 + .7 * min(1, a[i].color[0]) ** 1.25
        b[i].color = (b[i].color[0] * k, b[i].color[1] * k, b[i].color[2] * k, 1)
    me.color_attributes.remove(me.color_attributes["AO"])
    me.color_attributes.active_color = me.color_attributes["Base"]
for i, k in enumerate(used):
    kit[k].location = ((i % 10) * 16, 200 + (i // 10) * 16, 0)
shell_c.hide_render = prop_c.hide_render = False
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, NAME + ".blend"), compress=True)
if not FAST:
    sc.unit_settings.scale_length = .28
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, NAME + ".glb"), export_format="GLB", export_apply=True, export_vertex_color="ACTIVE", export_yup=True)
    bpy.ops.export_scene.fbx(filepath=os.path.join(OUT, NAME + "_kit.fbx"), use_mesh_modifiers=True, colors_type="LINEAR", object_types={"MESH"}, collection="Kit") if "collection" in bpy.ops.export_scene.fbx.get_rna_type().properties else bpy.ops.export_scene.fbx(filepath=os.path.join(OUT, NAME + ".fbx"), use_mesh_modifiers=True, colors_type="LINEAR", object_types={"MESH"})
print("files %.0fs" % (time.time() - t0), flush=True)
