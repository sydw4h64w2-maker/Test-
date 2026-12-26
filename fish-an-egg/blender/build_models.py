"""Baut aus kits.json (Map) oder eggs.json/pets.json (Figuren) die Map-Modelle in Blender: gebrochene Kanten, weiche Schatten in den Ecken
(als Eckfarben), verdeckte Flächen entfernt. Ergebnis: <Name>.fbx (für Roblox) und <Name>.blend.

  lune run tests/export blender && python blender/build_models.py blender/kits.json blender/MapModels
"""
import json, math, sys
import bpy, numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

SRC, OUT = sys.argv[1], sys.argv[2]
SLICE = [int(x) for x in sys.argv[3].split("/")] if len(sys.argv) > 3 else [1, 1]   # z. B. 2/3 = zweites Drittel
FIGURES = not SRC.endswith("kits.json")
MAX_TRIS = 9000          # Roblox erlaubt 20.000 je Modell
AXES = np.array([[1, 0, 0], [0, 0, -1], [0, 1, 0]], float)  # Roblox (Y oben) -> Blender (Z oben)


def block(bevel):
    """Einheitswürfel-Ecken als Vorzeichen; mit bevel>0 gebrochene Kanten. Liefert Funktion(size)->verts, faces, kinds"""
    faces, kinds, corners = [], [], []
    if not bevel:
        corners = [(x, y, z) for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)]
        faces = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
        return np.array(corners, float), np.zeros((8, 3)), faces, [0] * 6
    index = {}
    for x in (-1, 1):
        for y in (-1, 1):
            for z in (-1, 1):
                for axis in range(3):
                    index[(x, y, z, axis)] = len(corners)
                    corners.append((x, y, z, axis))
    signs = np.array([c[:3] for c in corners], float)
    inset = np.array([[0 if a == c[3] else 1 for a in range(3)] for c in corners], float)
    def add(ids, kind):
        p = signs[ids] - signs[ids] * inset[ids] * 0.2
        normal = np.cross(p[1] - p[0], p[2] - p[0])
        faces.append(tuple(ids) if normal @ p.mean(0) > 0 else tuple(reversed(ids))); kinds.append(kind)
    for axis in range(3):
        u, v = [a for a in range(3) if a != axis]
        for s in (-1, 1):
            ring = []
            for su, sv in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                c = [0, 0, 0]; c[axis], c[u], c[v] = s, su, sv
                ring.append(index[(*c, axis)])
            add(ring, 0)
        for su in (-1, 1):      # Kante entlang axis
            for sv in (-1, 1):
                a, b = [0, 0, 0], [0, 0, 0]
                a[axis], b[axis] = -1, 1
                a[u] = b[u] = su; a[v] = b[v] = sv
                add([index[(*a, u)], index[(*b, u)], index[(*b, v)], index[(*a, v)]], 1)
    for x in (-1, 1):
        for y in (-1, 1):
            for z in (-1, 1):
                add([index[(x, y, z, a)] for a in range(3)], 1)
    return signs, inset, faces, kinds


def round_shape(kind):
    if kind == "Ball":
        verts, faces, seg, rings = [], [], 12, 7
        for r in range(1, rings):
            for s in range(seg):
                a, b = math.pi * r / rings, 2 * math.pi * s / seg
                verts.append((math.sin(a) * math.cos(b), math.cos(a), math.sin(a) * math.sin(b)))
        verts += [(0, 1, 0), (0, -1, 0)]
        for r in range(rings - 2):
            for s in range(seg):
                n = (s + 1) % seg
                faces.append((r * seg + s, r * seg + n, (r + 1) * seg + n, (r + 1) * seg + s))
        top, bottom, last = len(verts) - 2, len(verts) - 1, (rings - 2) * seg
        for s in range(seg):
            n = (s + 1) % seg
            faces += [(top, n, s), (bottom, last + s, last + n)]
    else:                       # Zylinder entlang X mit gebrochenem Rand
        verts, faces, seg = [], [], 16
        for x, r in ((-1, .9), (-.9, 1), (.9, 1), (1, .9)):
            verts += [(x, r * math.cos(2 * math.pi * s / seg), r * math.sin(2 * math.pi * s / seg)) for s in range(seg)]
        for ring in range(3):
            for s in range(seg):
                n = (s + 1) % seg
                faces.append((ring * seg + s, (ring + 1) * seg + s, (ring + 1) * seg + n, ring * seg + n))
        faces += [tuple(range(seg)), tuple(reversed(range(3 * seg, 4 * seg)))]
    v = np.array(verts, float)
    fixed = []
    for f in faces:             # Normalen nach aussen
        p = v[list(f)]
        fixed.append(f if np.cross(p[1] - p[0], p[2] - p[0]) @ p.mean(0) > 0 else tuple(reversed(f)))
    return v, fixed


SHAPES = {k: round_shape(k) for k in ("Ball", "Cylinder")}
HEMI = []
for i in range(20):             # gleichmässig verteilte Richtungen der oberen Halbkugel
    z = math.sqrt((i + .5) / 20); a = i * 2.39996; r = math.sqrt(1 - z * z)
    HEMI.append((r * math.cos(a), r * math.sin(a), z))


def build(key, pieces, bevel):
    verts, faces, colors, kinds, owner = [], [], [], [], []
    centers, inverse, halves = [], [], []
    for number, p in enumerate(pieces):
        c, size = p["c"], np.array(p["s"]) / 2
        rot = np.array(c[3:]).reshape(3, 3)
        if p["h"] in SHAPES:
            local, shape_faces = SHAPES[p["h"]]
            local, shape_kinds = local * size, [0] * len(shape_faces)
            halves.append(size * 0)      # runde Teile verdecken nichts
        else:
            width = min(.09, size.min() * .3) if bevel and (not FIGURES or size.min() > .13) else 0
            signs, inset, shape_faces, shape_kinds = block(width)
            local = signs * size - signs * inset * width
            halves.append(size)
        world = (local @ rot.T + np.array(c[:3])) @ AXES.T
        start = len(verts)
        verts += world.tolist()
        faces += [tuple(start + i for i in f) for f in shape_faces]
        colors += [p["col"]] * len(shape_faces); kinds += shape_kinds; owner += [number] * len(shape_faces)
        centers.append(c[:3]); inverse.append(rot)
    v = np.array(verts)
    centers, inverse, halves, owner = np.array(centers), np.array(inverse), np.array(halves), np.array(owner)

    # Flächen, die ganz in einem anderen Teil stecken, weglassen
    keep = []
    for i, f in enumerate(faces):
        pts = v[list(f)]
        pts = np.vstack([pts, pts.mean(0)]) @ AXES
        inside = (np.abs(np.einsum("nji,npj->npi", inverse, pts[None] - centers[:, None])) <= halves[:, None] - 1e-4).all(2).all(1)
        inside[owner[i]] = False
        keep.append(not inside.any())
    faces = [f for f, k in zip(faces, keep) if k]; colors = [c for c, k in zip(colors, keep) if k]; kinds = [c for c, k in zip(kinds, keep) if k]

    # Umgebungsverdeckung je Flächenecke, leicht zur Mitte versetzt
    tree = BVHTree.FromPolygons([Vector(p) for p in v], faces)
    reach = min(3.0, float((v.max(0) - v.min(0)).max()) * .3)
    corner = []
    for f, color, kind in zip(faces, colors, kinds):
        pts = v[list(f)]
        n = np.cross(pts[1] - pts[0], pts[2] - pts[0]); n = Vector(n / (np.linalg.norm(n) + 1e-9))
        t = n.orthogonal().normalized(); b = n.cross(t)
        rays = [t * x + b * y + n * z for x, y, z in HEMI]
        mid = pts.mean(0)
        up = 1.0 + .07 * n.z            # oben etwas heller, unten dunkler
        for p in (pts if kind == 0 else [mid]):
            origin = Vector(p * .7 + mid * .3) + n * .02
            hits = 0
            for ray in rays:
                hit = tree.ray_cast(origin, ray, reach)
                if hit[0] is not None:
                    hits += 1 - hit[3] / reach * .6
            light = max(.55, 1 - .5 * hits / len(rays)) * up
            value = [min(1, x * light) for x in color]
            if kind:                    # gebrochene Kanten fangen Licht
                value = [x + (1 - x) * .16 for x in value]
            corner += [(*value, 1)] * (len(f) if kind else 1)

    mesh = bpy.data.meshes.new(key)
    mesh.from_pydata([tuple(p) for p in v], [], faces)
    layer = mesh.color_attributes.new("Col", "BYTE_COLOR", "CORNER")
    layer.data.foreach_set("color_srgb", np.array(corner, dtype=np.float32).ravel())
    mesh.materials.append(material)
    obj = bpy.data.objects.new(key, mesh)
    bpy.context.collection.objects.link(obj)
    bpy.context.view_layer.objects.active = obj
    import bmesh
    bm = bmesh.new(); bm.from_mesh(mesh)
    bmesh.ops.delete(bm, geom=[x for x in bm.verts if not x.link_faces], context="VERTS")
    bm.to_mesh(mesh); bm.free()
    return sum(len(f) - 2 for f in faces), obj


bpy.ops.wm.read_factory_settings(use_empty=True)
material = bpy.data.materials.new("Map")
material.use_nodes = True
nodes = material.node_tree
attribute = nodes.nodes.new("ShaderNodeVertexColor"); attribute.layer_name = "Col"
shader = nodes.nodes["Principled BSDF"]; shader.inputs["Roughness"].default_value = .75
nodes.links.new(attribute.outputs["Color"], shader.inputs["Base Color"])

kits = json.load(open(SRC))
owners = sorted({k.split("_")[0] for k in kits})
owners = set(owners[len(owners) * (SLICE[0] - 1) // SLICE[1]:len(owners) * SLICE[0] // SLICE[1]])
kits = {k: v for k, v in kits.items() if k.split("_")[0] in owners}
total, most = 0, ("", 0)
for key in sorted(kits):
    pieces = kits[key]
    fine = len(pieces) * 44 <= MAX_TRIS and not key.startswith(("Tree", "Pine", "Wall", "Ivy", "Bush"))
    tris, obj = build(key, pieces, fine)
    total += tris; most = max(most, (key, tris), key=lambda x: x[1])
    assert tris < 20000, key
print(len(kits), "Modelle,", total, "Dreiecke, grösstes:", most)
bpy.ops.wm.save_as_mainfile(filepath=OUT + ".blend", compress=True)
bpy.ops.export_scene.fbx(filepath=OUT + ".fbx", object_types={"MESH"}, axis_up="Y", axis_forward="-Z",
                         bake_space_transform=True, colors_type="SRGB", mesh_smooth_type="FACE", add_leaf_bones=False, bake_anim=False)
