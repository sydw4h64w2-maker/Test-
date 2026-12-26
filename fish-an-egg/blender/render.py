"""Rendert die ganze Map mit den Blender-Modellen:
  python blender/render.py MapModels.blend scene.json ausgabe.png  kameraX,Y,Z  blickX,Y,Z  winkel [nacht 0..1]"""
import json, math, sys
import bpy, numpy as np
from mathutils import Matrix, Vector

blend, scene_file, out, cam, look, fov, *rest = sys.argv[-7:] if len(sys.argv) > 7 else sys.argv[-6:]
night = float(rest[0]) if rest else 0
bpy.ops.wm.open_mainfile(filepath=blend)
data = json.load(open(scene_file))
SWAP = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))
scene = bpy.context.scene
templates = {o.name: o.data for o in scene.objects}
for o in list(scene.objects):
    bpy.data.objects.remove(o)

def matrix(c):
    return Matrix(((c[3], c[4], c[5], c[0]), (c[6], c[7], c[8], c[1]), (c[9], c[10], c[11], c[2]), (0, 0, 0, 1)))

for p in data["placed"]:
    o = bpy.data.objects.new(p["k"], templates[p["k"]])
    o.matrix_world = SWAP @ matrix(p["c"]) @ Matrix.Scale(p["s"], 4) @ SWAP.inverted()
    scene.collection.objects.link(o)

def material(name, neon, alpha, water):
    m = bpy.data.materials.new(name); m.use_nodes = True; t = m.node_tree; s = t.nodes["Principled BSDF"]
    a = t.nodes.new("ShaderNodeVertexColor"); a.layer_name = "Col"
    t.links.new(a.outputs[0], s.inputs["Base Color"]); s.inputs["Roughness"].default_value = .08 if water else .7
    s.inputs["Alpha"].default_value = alpha
    if neon:
        t.links.new(a.outputs[0], s.inputs["Emission Color"]); s.inputs["Emission Strength"].default_value = 1.4
    return m

groups = {}
for p in data["parts"]:
    groups.setdefault((bool(p["n"]), round(p["t"], 1), bool(p["w"]), p["h"]), []).append(p)
for (neon, clear, water, shape), items in groups.items():
    if shape == "Block":
        base = np.array([(x, y, z) for x in (-.5, .5) for y in (-.5, .5) for z in (-.5, .5)])
        faces = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
    elif shape == "Cylinder":
        ring = [(math.cos(i * math.pi / 16) / 2, math.sin(i * math.pi / 16) / 2) for i in range(32)]
        base = np.array([(x, a, b) for x in (-.5, .5) for a, b in ring])
        faces = [(i, (i + 1) % 32, 32 + (i + 1) % 32, 32 + i) for i in range(32)] + [tuple(range(32)), tuple(range(32, 64))]
    else:
        base = np.array([(math.sin(a) * math.cos(b) / 2, math.cos(a) / 2, math.sin(a) * math.sin(b) / 2) for a in np.linspace(.001, math.pi - .001, 17) for b in np.linspace(0, 2 * math.pi, 32, False)])
        faces = [(r * 32 + i, r * 32 + (i + 1) % 32, (r + 1) * 32 + (i + 1) % 32, (r + 1) * 32 + i) for r in range(16) for i in range(32)]
    V, F, C = [], [], []
    for p in items:
        c = p["c"]; k = len(V)
        w = (base * p["s"]) @ np.array(c[3:]).reshape(3, 3).T + c[:3]
        V += [(x, -z, y) for x, y, z in w]; F += [tuple(k + i for i in f) for f in faces]
        C += [(*p["col"], 1)] * sum(map(len, faces))
    m = bpy.data.meshes.new("Teile"); m.from_pydata(V, [], F)
    m.color_attributes.new("Col", "BYTE_COLOR", "CORNER").data.foreach_set("color_srgb", np.array(C, np.float32).ravel())
    m.materials.append(material("Teile", neon, 1 - clear, water))
    scene.collection.objects.link(bpy.data.objects.new("Teile", m))

vec = lambda s: (lambda x, y, z: Vector((x, -z, y)))(*map(float, s.split(",")))
camera = bpy.data.objects.new("Kamera", bpy.data.cameras.new("Kamera")); scene.collection.objects.link(camera); scene.camera = camera
camera.location = vec(cam); camera.rotation_euler = (vec(look) - vec(cam)).to_track_quat("-Z", "Y").to_euler()
camera.data.sensor_fit = "VERTICAL"; camera.data.angle = math.radians(float(fov)); camera.data.clip_end = 3000
sun = bpy.data.objects.new("Sonne", bpy.data.lights.new("Sonne", "SUN")); scene.collection.objects.link(sun)
sun.data.energy = 3.6 * (1 - night) + .5; sun.data.angle = .03; sun.data.color = (1, .95, .84) if night < .5 else (.6, .55, 1)
sun.rotation_euler = Vector((-.55, -.42, -.85)).to_track_quat("-Z", "Y").to_euler()
world = bpy.data.worlds.new("Himmel"); scene.world = world; world.use_nodes = True
day, dark = np.array((.24, .55, .95)), np.array((.05, .03, .16))
world.node_tree.nodes["Background"].inputs[0].default_value = (*(day * (1 - night) + dark * night), 1)
world.node_tree.nodes["Background"].inputs[1].default_value = .9 + night * 1.6
scene.render.engine = "CYCLES"; scene.cycles.samples = 14; scene.cycles.use_denoising = True; scene.cycles.max_bounces = 4
scene.cycles.transparent_max_bounces = 8
scene.view_settings.view_transform = "Standard"; scene.view_settings.exposure = -.1
scene.render.resolution_x, scene.render.resolution_y = 1120, 672
scene.render.filepath = out
bpy.ops.render.render(write_still=True)
