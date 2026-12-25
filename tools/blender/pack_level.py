"""python tools/blender/pack_level.py <raw.pkl> : writes src/ServerStorage/Levels/<Name>/ (Luau modules read by
ServerStorage/ModelFactory/LevelMesh). Needs `pip install zstandard`.
One mesh = u16 vertex count, u16 triangle count, 6 f32 (low corner, size), then per vertex u16 x y z, i8 normal, u8 colour,
then u16 x 3 per triangle; Roblox axes (x, z, -y). All meshes of a module: one zstd block in base64."""
import sys, pickle, struct, base64, os, json, shutil, math
import zstandard
R = pickle.load(open(sys.argv[1], "rb"))
NAME = R["name"]
# lights and marks always come fresh from the level file: changing them needs no Blender run
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import types
sys.modules.setdefault("bpy", types.ModuleType("bpy"))
sys.modules.setdefault("bmesh", types.ModuleType("bmesh"))
_mu = types.ModuleType("mathutils")
_mu.Vector = _mu.Matrix = _mu.Euler = object
_mu.noise = types.ModuleType("mathutils.noise")
sys.modules.setdefault("mathutils", _mu)
_L = __import__("levels." + NAME.lower(), fromlist=["x"])
R["lights"], R["marks"] = _L.LIGHTS, _L.MARKS
OUT = os.path.join(os.path.dirname(__file__), "..", "..", "src", "ServerStorage", "Levels", NAME)
os.makedirs(OUT, exist_ok=True)
for f in os.listdir(OUT):
    if f.endswith(".luau"):
        os.remove(os.path.join(OUT, f))
MAXC = 150_000
HEAD = "--!strict\n-- Made by tools/blender/pack_level.py from tools/blender/levels/%s.py. Do not edit by hand.\n" % NAME.lower()


def rb(p):
    return (p[0], p[2], -p[1])


def encode(g):
    P, N, C, T = [rb(p) for p in g[0]], [rb(n) for n in g[1]], g[2], g[3]
    lo = [min(p[i] for p in P) for i in range(3)]
    sz = [max(max(p[i] for p in P) - lo[i], .001) for i in range(3)]
    b = bytearray(struct.pack("<HH6f", len(P), len(T), *lo, *sz))
    for p, n, c in zip(P, N, C):
        b += struct.pack("<3H3b3B", *(round((p[i] - lo[i]) / sz[i] * 65535) for i in range(3)), *(max(-127, min(127, round(q * 127))) for q in n), *c)
    for t in T:
        b += struct.pack("<3H", *t)
    return bytes(b), [lo[i] + sz[i] / 2 for i in range(3)], sz


def split(g, limit=9000):
    """big shells become pieces of at most `limit` triangles by place, so that streaming and culling can drop them"""
    if len(g[3]) <= limit:
        return [g]
    mid = [tuple(sum(g[0][i][k] for i in t) / 3 for k in (0, 1)) for t in g[3]]
    ax = 0 if max(m[0] for m in mid) - min(m[0] for m in mid) >= max(m[1] for m in mid) - min(m[1] for m in mid) else 1
    cut = sorted(m[ax] for m in mid)[len(mid) // 2]
    out = []
    for side in (True, False):
        ids, n = {}, ([], [], [], [])
        for t, m in zip(g[3], mid):
            if (m[ax] < cut) == side:
                q = []
                for i in t:
                    if i not in ids:
                        ids[i] = len(n[0])
                        for k in range(3):
                            n[k].append(g[k][i])
                    q.append(ids[i])
                n[3].append(tuple(q))
        if n[3]:
            out += split(n, limit)
    return out


meshes, block, mods = [], bytearray(), 0


def flush():
    global block, mods
    if block:
        mods += 1
        z = zstandard.ZstdCompressor(level=19).compress(bytes(block))
        s = base64.b64encode(z).decode()
        assert len(s) < 199_000, len(s)
        open(os.path.join(OUT, "Mesh%02d.luau" % mods), "w", newline="\n").write(HEAD + 'return "' + s + '"\n')
        block = bytearray()


# Roblox's Brick has white joints that glow on dark painted walls inside; painted block walls are smooth concrete
INSIDE = {"Brick": "Concrete"}


def add(kind, name, mat, g):
    if kind == "shell" and name != "Outside":
        mat = INSIDE.get(mat, mat)
    global block
    for piece in split(g):
        e, c, s = encode(piece)
        if len(zstandard.ZstdCompressor(level=6).compress(bytes(block) + e)) * 1.36 > MAXC:
            flush()
        meshes.append((kind, name, mat, mods + 1, len(block), c, s))
        block += e


for n, q in R["shell"].items():
    for mat, g in q.items():
        add("shell", n, mat, g)
for n, q in R["kit"].items():
    for mat, g in q.items():
        add("kit", n, mat, g)
flush()


def f(v):
    return ("%.3f" % v).rstrip("0").rstrip(".") if v % 1 else "%d" % v


def lua(v):
    if isinstance(v, bool):
        return "true" if v else "false"
    if v is None:
        return "false"
    if isinstance(v, str):
        return json.dumps(v)
    if isinstance(v, (int, float)):
        return f(v) if abs(v) > 5e-4 else "0"
    return "{ " + ", ".join(lua(q) for q in v) + " }"


def rows(k, r):
    return "\t%s = {\n%s\n\t},\n" % (k, "\n".join("\t\t" + lua(q) + "," for q in r))


body = "return {\n\tblocks = %d,\n" % mods
body += "\t-- kind, name, material, block, offset, centre, size\n" + rows("meshes", meshes)
body += "\t-- piece, position, turn (degrees), solid\n" + rows("props", [(k, rb((x, y, z)), t, s) for k, x, y, z, t, s in R["props"]])
body += "\t-- id, position of the foot, turn, width, height, leaf, needs\n" + rows("doors", [
    (d[0], rb((d[3], d[2], d[4]) if d[1] == "y" else (d[2], d[3], d[4])), 0 if d[1] == "y" else 90, d[5], d[6], d[7], d[8] or "") for d in R["doors"]])
body += "\t-- kind, position, colour, range, brightness, group, flicker\n" + rows("lights", [(l[0], rb(l[1:4]), l[4], l[5], l[6], l[7], l[8]) for l in R["lights"]])
body += "\t-- centre, size, material, slope (degrees, + = higher to the east)\n" + rows("solids", [(rb(c[:3]), (c[3], c[5], c[4]), c[8], c[7]) for c in R["colliders"]])
body += "\tmarks = {\n" + "".join("\t\t%s = { %s, %s },\n" % (m[0], lua(rb(m[1:4])), lua(m[4])) for m in R["marks"]) + "\t},\n"
body += "\t-- low corner, high corner\n\trooms = {\n" + "".join(
    "\t\t%s = { %s, %s },\n" % (n, lua((r[0], r[4], -r[3])), lua((r[2], r[4] + r[5], -r[1]))) for n, r in R["rooms"].items()) + "\t},\n}\n"
open(os.path.join(OUT, "init.luau"), "w", newline="\n").write(HEAD + body)
print(NAME, "meshes", len(meshes), "blocks", mods, "bytes", sum(os.path.getsize(os.path.join(OUT, q)) for q in os.listdir(OUT)))
