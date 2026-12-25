"""blender -b <level>.blend -P tools/blender/render_level.py -- <level module> <out folder> view=x,y,z,tx,ty,tz ...
Quick look at a built level with its own lamps (preview only, the game lights it itself)."""
import sys, os, math, importlib
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HERE, os.path.join(HERE, "levels")]
import bpy
from mathutils import Vector
argv = sys.argv[sys.argv.index("--") + 1:]
L, OUT = importlib.import_module(argv[0]), argv[1]
sc = bpy.context.scene
sc.render.engine, sc.cycles.samples, sc.cycles.use_denoising = "CYCLES", 14, True
sc.render.resolution_x, sc.render.resolution_y, sc.render.threads_mode, sc.render.threads = 800, 450, "FIXED", 4
sc.cycles.max_bounces = 3
sc.world.use_nodes = True
sc.world.node_tree.nodes["Background"].inputs[0].default_value = (.10, .12, .16, 1)
sc.view_settings.exposure = .6
for i, l in enumerate(L.LIGHTS):
    if l[7] == "red":
        continue
    d = bpy.data.lights.new("l%d" % i, "POINT")
    d.color, d.energy, d.shadow_soft_size = tuple(q / 255 for q in l[4]), l[5] * l[6] * 70, .5
    o = bpy.data.objects.new("l%d" % i, d)
    o.location = l[1:4]
    sc.collection.objects.link(o)
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
cam.data.lens = 19
sc.collection.objects.link(cam)
sc.camera = cam
for a in argv[2:]:
    n, v = a.split("=")
    v = [float(q) for q in v.split(",")]
    cam.location = v[:3]
    cam.rotation_euler = (Vector(v[3:]) - Vector(v[:3])).to_track_quat("-Z", "Y").to_euler()
    sc.render.filepath = os.path.join(OUT, n + ".png")
    bpy.ops.render.render(write_still=True)
