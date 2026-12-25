"""Small modelling library for the headless Blender pipeline. 1 Blender unit = 1 Roblox stud, Z up, +Y = north.

A `Mesh` collects faces with a colour and a Roblox material name. `to_object` turns it into a Blender object with
bevels and weighted normals. Colours are what the owner sees in Roblox before light: baked shading is multiplied in later.
"""
import math, random
import bpy, bmesh
from mathutils import Vector, Matrix, Euler


def col(r, g, b):
    return (r / 255, g / 255, b / 255)


class Mesh:
    def __init__(self, seed=1):
        self.v, self.f = [], []  # f: (indices, colour, material, smooth)
        self.rng = random.Random(seed)
        self.stack = [Matrix.Identity(4)]

    # transform stack ------------------------------------------------------------------------------------------------
    def push(self, x=0, y=0, z=0, rx=0, ry=0, rz=0, s=1):
        m = Matrix.Translation((x, y, z)) @ Euler([math.radians(a) for a in (rx, ry, rz)]).to_matrix().to_4x4()
        self.stack.append(self.stack[-1] @ m @ Matrix.Scale(s, 4))
        return self

    def pop(self):
        self.stack.pop()
        return self

    def vert(self, p):
        self.v.append(tuple(self.stack[-1] @ Vector(p)))
        return len(self.v) - 1

    def face(self, pts, c, mat, smooth=False):
        self.f.append(([self.vert(p) for p in pts], c, mat, smooth))

    # solids -----------------------------------------------------------------------------------------------------------
    def box(self, x, y, z, sx, sy, sz, c, mat, bevel=0.0, taper=1.0, skip=""):
        """centre x, y; z = bottom. bevel in studs; taper scales the top; skip = faces to leave out (b t n s e w)"""
        hx, hy, b = sx / 2, sy / 2, min(bevel, sx / 2.2, sy / 2.2, sz / 2.2)
        if b <= 0:
            t = taper
            p = [(x - hx, y - hy, z), (x + hx, y - hy, z), (x + hx, y + hy, z), (x - hx, y + hy, z),
                 (x - hx * t, y - hy * t, z + sz), (x + hx * t, y - hy * t, z + sz),
                 (x + hx * t, y + hy * t, z + sz), (x - hx * t, y + hy * t, z + sz)]
            for k, q in (("b", (3, 2, 1, 0)), ("t", (4, 5, 6, 7)), ("s", (0, 1, 5, 4)), ("n", (2, 3, 7, 6)),
                         ("e", (1, 2, 6, 5)), ("w", (3, 0, 4, 7))):
                if k not in skip:
                    self.face([p[i] for i in q], c, mat)
            return
        # chamfered box: three nested outlines share smooth normals, so edges catch the light
        def ring(i, zz, t=1.0):
            a, d = (hx - i) * t, (hy - i) * t
            e = b - i if i < b else 0
            if e > 0:
                return [(x - a + e, y - d, zz), (x + a - e, y - d, zz), (x + a, y - d + e, zz), (x + a, y + d - e, zz),
                        (x + a - e, y + d, zz), (x - a + e, y + d, zz), (x - a, y + d - e, zz), (x - a, y - d + e, zz)]
            return [(x - a, y - d, zz), (x + a, y - d, zz), (x + a, y - d, zz), (x + a, y + d, zz),
                    (x + a, y + d, zz), (x - a, y + d, zz), (x - a, y + d, zz), (x - a, y - d, zz)]
        rings = [ring(b, z), ring(0, z + b), ring(0, z + sz - b, taper), ring(b, z + sz, taper)]
        ids = [[self.vert(p) for p in r] for r in rings]
        for a, d in zip(ids, ids[1:]):
            for i in range(8):
                j = (i + 1) % 8
                self.f.append(([a[i], a[j], d[j], d[i]], c, mat, True))
        if "b" not in skip:
            self.f.append((list(reversed(ids[0])), c, mat, True))
        if "t" not in skip:
            self.f.append((ids[3], c, mat, True))

    def cyl(self, x, y, z, r, h, c, mat, n=14, r2=None, axis="z", caps=True, arc=360, smooth=True):
        r2 = r if r2 is None else r2
        full = arc >= 360
        k = n if full else n + 1

        def at(a, rr, d):
            u, w = math.cos(a) * rr, math.sin(a) * rr
            return {"z": (x + u, y + w, z + d), "x": (x + d, y + u, z + w), "y": (x + w, y + d, z + u)}[axis]

        lo = [self.vert(at(math.radians(arc) * i / n, r, 0)) for i in range(k)]
        hi = [self.vert(at(math.radians(arc) * i / n, r2, h)) for i in range(k)]
        for i in range(n):
            j = (i + 1) % k
            self.f.append(([lo[i], lo[j], hi[j], hi[i]], c, mat, smooth))
        if caps and full:
            self.f.append((list(reversed(lo)), c, mat, False))
            self.f.append((hi, c, mat, False))

    def lathe(self, x, y, prof, c, mat, n=16):
        """prof: [(radius, z)] from the bottom up"""
        rows = [[self.vert((x + math.cos(2 * math.pi * i / n) * r, y + math.sin(2 * math.pi * i / n) * r, z))
                 for i in range(n)] for r, z in prof]
        for a, b in zip(rows, rows[1:]):
            for i in range(n):
                j = (i + 1) % n
                self.f.append(([a[i], a[j], b[j], b[i]], c, mat, True))
        self.f.append((list(reversed(rows[0])), c, mat, False))
        self.f.append((rows[-1], c, mat, False))

    def tube(self, pts, r, c, mat, n=7):
        """round bar or cable through the points"""
        pts = [Vector(p) for p in pts]
        rows = []
        for i, p in enumerate(pts):
            d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
            a = d.cross(Vector((0, 0, 1)) if abs(d.z) < 0.9 else Vector((1, 0, 0))).normalized()
            b = a.cross(d)
            rows.append([self.vert(p + (a * math.cos(t) + b * math.sin(t)) * r)
                         for t in (2 * math.pi * k / n for k in range(n))])
        for a, b in zip(rows, rows[1:]):
            for i in range(n):
                j = (i + 1) % n
                self.f.append(([a[j], a[i], b[i], b[j]], c, mat, True))
        self.f.append((rows[0], c, mat, False))
        self.f.append((list(reversed(rows[-1])), c, mat, False))

    def prism(self, poly, y0, y1, c, mat, smooth=False):
        """polygon in x, z (counter-clockwise seen from -y) pulled along y"""
        a = [self.vert((p[0], y0, p[1])) for p in poly]
        b = [self.vert((p[0], y1, p[1])) for p in poly]
        self.f.append((a, c, mat, False))
        self.f.append((list(reversed(b)), c, mat, False))
        for i in range(len(poly)):
            j = (i + 1) % len(poly)
            self.f.append(([a[j], a[i], b[i], b[j]], c, mat, smooth))

    def rubble(self, x, y, z, s, c, mat):
        """a broken lump"""
        r = self.rng
        self.push(x, y, z, r.uniform(-30, 30), r.uniform(-30, 30), r.uniform(0, 360))
        pts = []
        for sx in (-1, 1):
            for sy in (-1, 1):
                for sz in (-1, 1):
                    pts.append(Vector((sx, sy, sz * r.uniform(.4, .9))) * s * r.uniform(.45, .75))
        bm = bmesh.new()
        for p in pts:
            bm.verts.new(p)
        bmesh.ops.convex_hull(bm, input=bm.verts)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        for f in bm.faces:
            self.face([v.co for v in f.verts], c, mat)
        bm.free()
        self.pop()

    def panel(self, o, u, v, lu, lv, c, mat, cell=2.6, holes=(), shade=None):
        """flat surface from o along u and v with rectangular holes (u0, v0, u1, v1), cut into cells for baked light.
        normal = u x v. shade(u, v) -> colour factor (or one for each of r, g, b)"""
        o, u, v = Vector(o), Vector(u), Vector(v)

        def cuts(n, marks):
            s = {0.0, float(n)} | {float(min(max(m, 0), n)) for m in marks}
            s = sorted(s)
            out = [s[0]]
            for a, b in zip(s, s[1:]):
                if b - a < 1e-4:
                    continue
                k = max(1, round((b - a) / cell))
                out += [a + (b - a) * i / k for i in range(1, k + 1)]
            return out
        us = cuts(lu, [h[0] for h in holes] + [h[2] for h in holes])
        vs = cuts(lv, [h[1] for h in holes] + [h[3] for h in holes])
        grid = {}

        def at(i, j):
            if (i, j) not in grid:
                grid[i, j] = self.vert(o + u * us[i] + v * vs[j])
            return grid[i, j]
        for i in range(len(us) - 1):
            for j in range(len(vs) - 1):
                cu, cv = (us[i] + us[i + 1]) / 2, (vs[j] + vs[j + 1]) / 2
                if any(h[0] < cu < h[2] and h[1] < cv < h[3] for h in holes):
                    continue
                q = []  # one colour per corner, so stains blend instead of making tiles
                for x, y in ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)):
                    k = shade(us[x], vs[y]) if shade else 1
                    q.append(tuple(min(1, w * f) for w, f in zip(c, k if isinstance(k, tuple) else (k, k, k))))
                self.f.append(([at(i, j), at(i + 1, j), at(i + 1, j + 1), at(i, j + 1)], q, mat, False))

    # to Blender -----------------------------------------------------------------------------------------------------
    def to_object(self, name, collection=None):
        me = bpy.data.meshes.new(name)
        me.from_pydata(self.v, [], [f[0] for f in self.f])
        mats = {}
        for f in self.f:
            if f[2] not in mats:
                mats[f[2]] = len(mats)
                me.materials.append(material(f[2]))
        base = me.color_attributes.new("Base", "FLOAT_COLOR", "CORNER")
        i = 0
        for p, f in zip(me.polygons, self.f):
            p.material_index, p.use_smooth = mats[f[2]], f[3]
            for k in range(len(f[0])):
                base.data[i].color = (*(f[1][k] if isinstance(f[1], list) else f[1]), 1)
                i += 1
        me.validate(clean_customdata=False)
        ob = bpy.data.objects.new(name, me)
        (collection or bpy.context.scene.collection).objects.link(ob)
        w = ob.modifiers.new("Normals", "WEIGHTED_NORMAL")
        w.keep_sharp, w.weight = True, 60
        return ob


def material(name):
    m = bpy.data.materials.get(name)
    if not m:
        m = bpy.data.materials.new(name)
        m.use_nodes = True
        nt = m.node_tree
        a = nt.nodes.new("ShaderNodeVertexColor")
        a.layer_name = "Base"
        nt.links.new(a.outputs[0], nt.nodes["Principled BSDF"].inputs["Base Color"])
        nt.nodes["Principled BSDF"].inputs["Metallic"].default_value = 0.8 if "Metal" in name else 0.0
        nt.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.45 if name in ("Metal", "CeramicTiles") else 0.8
        if name == "Neon":
            nt.links.new(a.outputs[0], nt.nodes["Principled BSDF"].inputs["Emission Color"])
            nt.nodes["Principled BSDF"].inputs["Emission Strength"].default_value = 6
    return m
