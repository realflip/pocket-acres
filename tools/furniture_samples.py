"""Pocket Acres: furniture sample sets for the interior rework (Marlon picks one).

Run in a background Blender:
  blender -b --factory-startup --python tools/furniture_samples.py -- <out_dir>
Builds the same cosy room corner (bed, armchair, side table + lamp, bookshelf, rug, plant,
window, picture) in three looks and renders one picture per look, with the chibi farmer
(game/assets/characters/chibi_a.glb at the game's scale) for size. Blender Z is up; 1 unit =
one game tile.
"""
import bpy, sys, os, math

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else os.path.join(ROOT, "renders", "furniture_samples")
os.makedirs(OUT, exist_ok=True)
CHIBI = os.path.join(ROOT, "game", "assets", "characters", "chibi_a.glb")

STYLES = {
    "A_soft_clay": {"title": "A: Soft clay", "bev": 0.09, "legs": False, "rough": 0.9,
        "wall": "f4e6d4", "floor": "d9b48a", "wood": "e0b98c", "fabric": "9fbf9a", "fabric2": "f0b8a0",
        "blanket": "a9c3d9", "pillow": "fbf3e6", "rug": "f2d0b8", "pot": "e08e6d", "leaf": "7fb069",
        "books": ["e8a598", "a9c3d9", "f2d38b", "9fbf9a"], "lamp": "fbe6c2"},
    "B_cottage_wood": {"title": "B: Cottage wood", "bev": 0.035, "legs": True, "rough": 0.7,
        "wall": "efe2c8", "floor": "b07a48", "wood": "c48a4e", "fabric": "b8473a", "fabric2": "e9dcc0",
        "blanket": "d8b46a", "pillow": "f6efe0", "rug": "8a3b30", "pot": "a8643c", "leaf": "5a9a45",
        "books": ["8a3b30", "3d5a73", "c9a24a", "4f7a45"], "lamp": "f6e2b0"},
    "C_chunky_toy": {"title": "C: Chunky toy", "bev": 0.06, "legs": True, "rough": 0.55,
        "wall": "fdf1dc", "floor": "e7c08f", "wood": "f2b45a", "fabric": "3aa3a0", "fabric2": "f27a5e",
        "blanket": "f2c94c", "pillow": "ffffff", "rug": "5aa6d9", "pot": "f27a5e", "leaf": "48b04a",
        "books": ["f27a5e", "3aa3a0", "f2c94c", "8f6fd1"], "lamp": "fff0c8"},
    # Mixes (Marlon: the more variety the better).
    "D_clay_cottage": {"title": "D: Clay cottage (A shapes, B colours)", "bev": 0.09, "legs": False, "rough": 0.85,
        "wall": "efe2c8", "floor": "b07a48", "wood": "c48a4e", "fabric": "b8473a", "fabric2": "e9dcc0",
        "blanket": "d8b46a", "pillow": "f6efe0", "rug": "8a3b30", "pot": "a8643c", "leaf": "5a9a45",
        "books": ["8a3b30", "3d5a73", "c9a24a", "4f7a45"], "lamp": "f6e2b0"},
    "E_pastel_wood": {"title": "E: Pastel wood (B shapes, A colours)", "bev": 0.035, "legs": True, "rough": 0.75,
        "wall": "f4e6d4", "floor": "c9a27a", "wood": "d9b48a", "fabric": "9fbf9a", "fabric2": "f0b8a0",
        "blanket": "a9c3d9", "pillow": "fbf3e6", "rug": "f2d0b8", "pot": "e08e6d", "leaf": "7fb069",
        "books": ["e8a598", "a9c3d9", "f2d38b", "9fbf9a"], "lamp": "fbe6c2"},
    "F_toy_meadow": {"title": "F: Toy meadow (C shapes, greens and wood)", "bev": 0.06, "legs": True, "rough": 0.6,
        "wall": "f2f0dc", "floor": "d9b48a", "wood": "b98a52", "fabric": "6fae5a", "fabric2": "f2c94c",
        "blanket": "e86a6a", "pillow": "ffffff", "rug": "f2c94c", "pot": "c06a3e", "leaf": "48b04a",
        "books": ["e86a6a", "6fae5a", "f2c94c", "5aa6d9"], "lamp": "fff0c8"},
}

ONLY = [a for a in sys.argv[sys.argv.index("--") + 2:]] if "--" in sys.argv else []


def hexcol(h):
    h = h.lstrip("#")
    c = [int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)]
    c = [x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c]
    return (c[0], c[1], c[2], 1.0)


_mats = {}
def mat(h, rough=0.8, emit=0.0):
    key = (h, rough, emit)
    if key in _mats:
        return _mats[key]
    m = bpy.data.materials.new("M_" + h)
    m.use_nodes = True
    p = m.node_tree.nodes.get("Principled BSDF")
    p.inputs["Base Color"].default_value = hexcol(h)
    p.inputs["Roughness"].default_value = rough
    if emit > 0:
        p.inputs["Emission Color"].default_value = hexcol(h)
        p.inputs["Emission Strength"].default_value = emit
    _mats[key] = m
    return m


def _finish(o, m, bev, segs=4):
    o.data.materials.append(m)
    if bev > 0:
        b = o.modifiers.new("Bevel", "BEVEL")
        b.width = bev
        b.segments = segs
        b.limit_method = "NONE"
        try:
            b.harden_normals = True
        except Exception:
            pass
    for f in o.data.polygons:
        f.use_smooth = True
    return o


def box(size, loc, m, bev=0.04, rot=0.0):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc, rotation=(0, 0, rot))
    o = bpy.context.active_object
    o.scale = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    bev = min(bev, min(size) * 0.45)
    return _finish(o, m, bev)


def cyl(r, h, loc, m, bev=0.02, r2=None, verts=28):
    if r2 is None:
        bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=r, depth=h, location=loc)
    else:
        bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=r, radius2=r2, depth=h, location=loc)
    o = bpy.context.active_object
    return _finish(o, m, min(bev, h * 0.4, r * 0.4), 3)


def ball(r, loc, m, sz=(1, 1, 1)):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=12, radius=r, location=loc)
    o = bpy.context.active_object
    o.scale = sz
    return _finish(o, m, 0)


def clear():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete()
    for m in list(bpy.data.meshes):
        bpy.data.meshes.remove(m)


def room(s):
    B = s["bev"]
    R = s["rough"]
    wall, floor, wood = mat(s["wall"], 0.9), mat(s["floor"], 0.75), mat(s["wood"], R)
    fab, fab2 = mat(s["fabric"], 0.95), mat(s["fabric2"], 0.95)
    # Room shell: floor, back wall (+Y), left wall (-X), skirting.
    box((3.2, 3.2, 0.12), (0, 0, -0.06), floor, 0.01)
    box((3.3, 0.12, 1.7), (0.0, 1.66, 0.85), wall, 0.02)
    box((0.12, 3.3, 1.7), (-1.66, 0.0, 0.85), wall, 0.02)
    box((3.2, 0.04, 0.08), (0.0, 1.59, 0.04), wood, 0.01)
    box((0.04, 3.2, 0.08), (-1.59, 0.0, 0.04), wood, 0.01)
    # Rug.
    box((1.5, 1.05, 0.03), (0.35, 0.0, 0.015), mat(s["rug"], 0.95), min(0.012, B))
    # Bed against the back wall.
    bx, by = -0.85, 0.92
    box((0.92, 1.3, 0.2 if s["legs"] else 0.26), (bx, by, 0.16 if s["legs"] else 0.13), wood, B)
    if s["legs"]:
        for lx in (-0.4, 0.4):
            for ly in (-0.6, 0.6):
                box((0.07, 0.07, 0.1), (bx + lx, by + ly, 0.05), wood, 0.015)
    box((0.86, 1.22, 0.15), (bx, by, 0.33), mat(s["pillow"], 0.95), B * 1.1)
    box((0.9, 0.8, 0.07), (bx, by - 0.22, 0.42), mat(s["blanket"], 0.95), B * 0.8)
    ball(0.17, (bx, by + 0.45, 0.46), mat(s["pillow"], 0.95), (1.5, 0.75, 0.55))
    box((0.98, 0.1, 0.62), (bx, 1.55, 0.36), wood, B * 1.2)
    # Armchair, turned toward the room.
    a = math.radians(-35)
    ax, ay = 0.72, 0.35
    def rel(dx, dy):
        return (ax + dx * math.cos(a) - dy * math.sin(a), ay + dx * math.sin(a) + dy * math.cos(a))
    if s["legs"]:
        for lx in (-0.22, 0.22):
            for ly in (-0.18, 0.18):
                x, y = rel(lx, ly)
                cyl(0.03, 0.1, (x, y, 0.05), wood, 0.01)
    base_z = 0.1 if s["legs"] else 0.0
    x, y = rel(0, 0)
    box((0.62, 0.55, 0.2), (x, y, base_z + 0.1), fab, B * 1.2, a)
    box((0.48, 0.45, 0.1), (x, y, base_z + 0.25), fab2, B, a)
    x, y = rel(0, 0.24)
    box((0.62, 0.14, 0.5), (x, y, base_z + 0.35), fab, B * 1.3, a)
    for sx in (-0.27, 0.27):
        x, y = rel(sx, 0.0)
        box((0.12, 0.52, 0.32), (x, y, base_z + 0.26), fab, B * 1.3, a)
    x, y = rel(0.05, 0.12)
    ball(0.12, (x, y, base_z + 0.42), mat(s["pillow"], 0.95), (1.1, 0.6, 0.9))
    # Side table + lamp in the corner.
    tx, ty = 1.25, 1.2
    cyl(0.22, 0.05, (tx, ty, 0.43), wood, B * 0.5)
    cyl(0.05, 0.4, (tx, ty, 0.21), wood, 0.01)
    cyl(0.14, 0.03, (tx, ty, 0.02), wood, 0.01)
    ball(0.07, (tx, ty, 0.52), mat(s["pot"], 0.6))
    cyl(0.015, 0.14, (tx, ty, 0.62), wood, 0)
    cyl(0.16, 0.17, (tx, ty, 0.76), mat(s["lamp"], 0.9, 1.5), 0.01, r2=0.1)
    # Bookshelf on the left wall.
    sx_, sy_ = -1.42, -0.55
    box((0.32, 0.86, 1.15), (sx_, sy_, 0.575), wood, B)
    k = 0
    for row, z in enumerate((0.32, 0.66, 1.0)):
        box((0.26, 0.78, 0.03), (sx_ + 0.03, sy_, z - 0.12), wood, 0.01)
        y0 = sy_ - 0.33
        while y0 < sy_ + 0.3:
            w = 0.06 + (k % 3) * 0.015
            h = 0.17 + (k % 4) * 0.025
            box((0.2, w, h), (sx_ + 0.05, y0 + w / 2, z - 0.105 + h / 2), mat(s["books"][k % 4], 0.8), min(0.012, B * 0.4))
            y0 += w + 0.012
            k += 1
            if row == 1 and y0 > sy_ - 0.05:
                break
    ball(0.08, (sx_ + 0.05, sy_ + 0.22, 0.67), mat(s["leaf"], 0.9), (1, 1, 0.8))
    # Potted plant.
    px, py = 1.3, -1.15
    cyl(0.15, 0.24, (px, py, 0.12), mat(s["pot"], 0.7), B * 0.6, r2=0.12)
    for (dx, dy, dz, r) in ((0, 0, 0.42, 0.17), (0.09, 0.06, 0.32, 0.12), (-0.08, -0.04, 0.33, 0.12), (0.02, -0.08, 0.55, 0.1)):
        ball(r, (px + dx, py + dy, dz), mat(s["leaf"], 0.9))
    # Window on the back wall, and a picture on the left wall.
    box((0.78, 0.06, 0.62), (0.55, 1.6, 1.0), wood, 0.02)
    box((0.66, 0.065, 0.5), (0.55, 1.6, 1.0), mat("bfe0ee", 0.2, 0.6), 0.005)
    box((0.04, 0.07, 0.5), (0.55, 1.58, 1.0), wood, 0.005)
    box((0.06, 0.5, 0.4), (-1.6, 0.75, 1.1), wood, 0.02)
    box((0.065, 0.4, 0.3), (-1.6, 0.75, 1.1), mat(s["fabric2"], 0.9), 0.005)
    ball(0.07, (-1.56, 0.72, 1.08), mat(s["leaf"], 0.9), (0.3, 1.2, 1))


def chibi():
    if not os.path.exists(CHIBI):
        return
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=CHIBI)
    new = [o for o in bpy.data.objects if o not in before]
    for o in new:
        if o.parent is None:
            o.scale = (0.64, 0.64, 0.64)
            o.location = (0.05, -0.55, 0.0)
            o.rotation_euler = (o.rotation_euler[0], o.rotation_euler[1], math.radians(-45))
    # The male hair only (the game hides the other).
    for o in new:
        if o.name.startswith("Hair_F"):
            o.hide_render = True


def lights_and_camera(title):
    scn = bpy.context.scene
    w = bpy.data.worlds.new("W")
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = hexcol("efe3cf")
    w.node_tree.nodes["Background"].inputs[1].default_value = 0.9
    scn.world = w
    bpy.ops.object.light_add(type="SUN", location=(3, -2, 5))
    sun = bpy.context.active_object
    sun.data.energy = 2.6
    sun.data.color = (1.0, 0.92, 0.8)
    sun.data.angle = math.radians(12)
    sun.rotation_euler = (math.radians(50), 0, math.radians(35))
    bpy.ops.object.light_add(type="AREA", location=(0.5, 0.0, 2.2))
    ar = bpy.context.active_object
    ar.data.energy = 120
    ar.data.size = 2.5
    ar.data.color = (1.0, 0.85, 0.65)
    bpy.ops.object.light_add(type="POINT", location=(1.25, 1.2, 0.76))
    pt = bpy.context.active_object
    pt.data.energy = 25
    pt.data.color = (1.0, 0.75, 0.45)
    bpy.ops.object.camera_add(location=(5.2, -5.2, 5.4))
    cam = bpy.context.active_object
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = 4.0
    bpy.ops.object.empty_add(location=(0.0, 0.25, 0.45))
    tgt = bpy.context.active_object
    c = cam.constraints.new("TRACK_TO")
    c.target = tgt
    c.track_axis = "TRACK_NEGATIVE_Z"
    c.up_axis = "UP_Y"
    scn.camera = cam
    for eng in ("BLENDER_EEVEE_NEXT", "BLENDER_EEVEE"):
        try:
            scn.render.engine = eng
            break
        except Exception:
            pass
    try:
        scn.eevee.taa_render_samples = 48
    except Exception:
        pass
    try:
        scn.eevee.use_shadows = True
    except Exception:
        pass
    scn.render.resolution_x = 1280
    scn.render.resolution_y = 960
    scn.render.film_transparent = False
    try:
        scn.view_settings.view_transform = "AgX"
    except Exception:
        pass


done = []
for key, s in STYLES.items():
    if ONLY and key not in ONLY:
        continue
    clear()
    _mats.clear()
    room(s)
    chibi()
    lights_and_camera(s["title"])
    path = os.path.join(OUT, key + ".png")
    bpy.context.scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    done.append(path)
print("FURNITURE_SAMPLES_DONE", done)
