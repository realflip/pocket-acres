"""The market's shopkeepers (build-9j): our own chibi models dressed up in Blender, rendered as
portraits into game/ui/icons/portrait_<name>.png. All our own work, no outside art.

    pip install bpy      (or: blender -b --factory-startup --python tools/make_portraits.py -- ...)
    python tools/make_portraits.py [rosa walt dale june] [--out folder]
"""
import math
import os
import sys

import bpy
from mathutils import Vector

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
OUT = ARGS[ARGS.index("--out") + 1] if "--out" in ARGS else os.path.join(ROOT, "game", "ui", "icons")
SIZE = 256


def lin(h):
    v = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return tuple(c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in v) + (1,)


def mat(name, hexc, rough=0.75):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = lin(hexc)
    b.inputs["Roughness"].default_value = rough
    return m


def outline_mat():
    """Dark, and see-through from behind: the shell round each part shows only at its edge."""
    m = bpy.data.materials.new("Outline")
    m.use_nodes = True
    t = m.node_tree
    t.nodes.clear()
    out = t.nodes.new("ShaderNodeOutputMaterial")
    mix = t.nodes.new("ShaderNodeMixShader")
    geo = t.nodes.new("ShaderNodeNewGeometry")
    dark = t.nodes.new("ShaderNodeEmission")
    dark.inputs[0].default_value = lin("3a2a22")
    clear = t.nodes.new("ShaderNodeBsdfTransparent")
    path = t.nodes.new("ShaderNodeLightPath")
    inv = t.nodes.new("ShaderNodeMath")
    inv.operation = "SUBTRACT"
    inv.inputs[0].default_value = 1.0
    t.links.new(path.outputs["Is Camera Ray"], inv.inputs[1])
    either = t.nodes.new("ShaderNodeMath")
    either.operation = "MAXIMUM"
    t.links.new(geo.outputs["Backfacing"], either.inputs[0])
    t.links.new(inv.outputs[0], either.inputs[1])  # light passes straight through it
    t.links.new(either.outputs[0], mix.inputs[0])
    t.links.new(dark.outputs[0], mix.inputs[1])
    t.links.new(clear.outputs[0], mix.inputs[2])
    t.links.new(mix.outputs[0], out.inputs[0])
    return m


LINE = None


def finish(o, m, edge=0.012, smooth=True, sub=0):
    o.data.materials.clear()
    o.data.materials.append(m)
    if smooth:
        for p in o.data.polygons:
            p.use_smooth = True
    if sub:
        s = o.modifiers.new("Sub", "SUBSURF")
        s.levels = s.render_levels = sub
    if edge:
        o.data.materials.append(LINE)
        s = o.modifiers.new("Edge", "SOLIDIFY")
        s.thickness = edge
        s.offset = 1
        s.use_flip_normals = True
        s.material_offset = 1
        s.use_rim = False
    return o


def grid(name, nu, nv, f, closed=True):
    """A surface from f(u, v), u round (0..1), v along (0..1)."""
    vs, fs = [], []
    for j in range(nv + 1):
        for i in range(nu):
            vs.append(f(i / nu, j / nv))
    for j in range(nv):
        for i in range(nu):
            a, b = j * nu + i, j * nu + (i + 1) % nu
            fs.append((a, b, b + nu, a + nu))
    me = bpy.data.meshes.new(name)
    me.from_pydata(vs, [], fs)
    me.update()
    o = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(o)
    return o


def ball(name, at, r, m, scale=(1, 1, 1), edge=0.012, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=32, ring_count=20, radius=r, location=at, rotation=rot)
    o = bpy.context.object
    o.name = name
    o.scale = scale
    return finish(o, m, edge)


def tube(name, pts, r, m, edge=0.008):
    c = bpy.data.curves.new(name, "CURVE")
    c.dimensions = "3D"
    c.bevel_depth = r
    c.bevel_resolution = 6
    s = c.splines.new("NURBS")
    s.points.add(len(pts) - 1)
    for p, q in zip(s.points, pts):
        p.co = (*q, 1)
    s.use_endpoint_u = True
    s.order_u = 3
    s.resolution_u = 16
    c.use_fill_caps = True
    o = bpy.data.objects.new(name, c)
    bpy.context.collection.objects.link(o)
    bpy.context.view_layer.objects.active = o
    o.select_set(True)
    bpy.ops.object.convert(target="MESH")
    o = bpy.context.object
    o.select_set(False)
    return finish(o, m, edge)


def hat(kind, felt, band, z=1.44, tilt=0.1):
    """cowboy: curled brim, pinched crown. sun: a wide soft straw brim. cap: a railroad cap."""
    parts = []
    felt_m, band_m = mat("Felt", felt, 0.9), mat("Band", band, 0.7)
    tau = math.tau
    if kind == "cap":
        def crown(u, v):
            a = u * tau
            r = 0.53 * (1.0 if v < 0.55 else math.cos((v - 0.55) / 0.45 * math.pi / 2) ** 0.55)
            puff = 1 + 0.05 * math.sin(math.pi * min(1, v / 0.6))
            return (math.cos(a) * r * puff, 0.03 + math.sin(a) * r * puff, 0.36 * min(1, v / 0.8) + 0.02 * v)
        parts.append(finish(grid("Cap", 48, 16, crown), felt_m))
        def ring(u, v):
            a = u * tau
            return (math.cos(a) * 0.545, 0.03 + math.sin(a) * 0.545, 0.09 * v - 0.01)
        parts.append(finish(grid("CapBand", 48, 2, ring), band_m))
        def peak(u, v):
            a = math.pi + u * math.pi  # the front half
            r = 0.52 + 0.3 * v * math.sin(u * math.pi) ** 0.6
            return (math.cos(a) * r * 0.98, 0.03 + math.sin(a) * r, 0.02 - 0.09 * v * math.sin(u * math.pi))
        n, m = 25, 6
        vs = [peak(i / (n - 1), j / m) for j in range(m + 1) for i in range(n)]
        fs = [(j * n + i, j * n + i + 1, (j + 1) * n + i + 1, (j + 1) * n + i) for j in range(m) for i in range(n - 1)]
        me = bpy.data.meshes.new("Peak")
        me.from_pydata(vs, [], fs)
        o = bpy.data.objects.new("Peak", me)
        bpy.context.collection.objects.link(o)
        t = o.modifiers.new("Thick", "SOLIDIFY")
        t.thickness = 0.03
        parts.append(finish(o, band_m))
    else:
        cow = kind == "cowboy"
        wide = 0.86 if cow else 0.9
        def brim(u, v):  # top face out, then back underneath
            a = u * tau
            w = v * 2 if v <= 0.5 else (1 - v) * 2
            r = 0.4 + (wide - 0.4) * w
            x, y = math.cos(a) * r, math.sin(a) * r * (0.94 if cow else 1.0)
            side = abs(math.cos(a))
            up = 0.3 * w ** 2.2 * side ** 2.5 - 0.07 * w ** 2 * abs(math.sin(a)) ** 3 if cow else -0.1 * w ** 1.6 + 0.018 * math.sin(a * 7) * w ** 3
            return (x, y, up + (0.022 if v <= 0.5 else -0.006))
        parts.append(finish(grid("Brim", 72, 20, brim), felt_m))
        def crown(u, v):
            a = u * tau
            h = 0.47 if cow else 0.36
            k = min(1.0, v / 0.72)
            r = 0.47 * (1 - 0.13 * k) * (1.0 if v < 0.72 else math.cos((v - 0.72) / 0.28 * math.pi / 2) ** 0.45)
            x, y = math.cos(a) * r, math.sin(a) * r * 1.05
            z_ = h * (k if v < 0.72 else 1 + 0.05 * math.sin((v - 0.72) / 0.28 * math.pi / 2))
            if cow:
                front = max(0.0, -math.sin(a))
                x *= 1 - 0.3 * front ** 1.5 * k ** 2  # pinched at the front
                z_ -= 0.13 * math.exp(-(x / 0.13) ** 2) * max(0.0, k - 0.55) / 0.45  # the crease
                z_ += 0.03 * front * k
            return (x, y, z_)
        parts.append(finish(grid("Crown", 64, 26, crown), felt_m))
        def ring(u, v):
            a = u * tau
            r = 0.485 - 0.012 * v
            return (math.cos(a) * r, math.sin(a) * r * 1.05, 0.025 + 0.085 * v)
        parts.append(finish(grid("Band", 64, 2, ring), band_m))
    e = bpy.data.objects.new("Hat", None)
    bpy.context.collection.objects.link(e)
    for p in parts:
        p.parent = e
    e.location = (0, 0.03, z)
    e.rotation_euler = (-tilt, 0.05, 0)
    return e


KEEPERS = {
    # hair F / M, colours for the chibi's own materials, hat
    "rosa": {"hair": "F", "A_hair": "7a3b22", "A_brow": "5e2c19", "A_skin": "e8b48c", "A_tee": "7fa65a", "A_denim": "f0e2c0", "A_red": "e2a63a", "A_gold": "a8642e", "hat": ("sun", "e3c27a", "8a9a4a", 1.45, 0.16)},
    "walt": {"hair": "M", "A_hair": "d9d4ca", "A_brow": "bdb6a8", "A_skin": "f0c8a8", "A_tee": "b5443a", "A_denim": "a8794c", "A_red": "f0e6d0", "A_gold": "d8b25a", "hat": ("cowboy", "7a5236", "3f2a1c", 1.42, 0.12)},
    "dale": {"hair": "M", "A_hair": "2f2119", "A_brow": "241812", "A_skin": "a8734c", "A_tee": "c9c3b4", "A_denim": "3f5f86", "A_red": "c4483e", "A_gold": "d8b25a", "CH_blush": "b5604a", "hat": ("cap", "4a6a90", "33496a", 1.42, 0.14)},
    "june": {"hair": "F", "A_hair": "e0b45c", "A_brow": "b98a3c", "A_skin": "fad4b8", "A_tee": "7fa8cc", "A_denim": "4a6d9c", "A_red": "c4483e", "A_gold": "e6c04a", "hat": ("cowboy", "f0e4cc", "a8543a", 1.42, 0.12)},
}


def extras(who, k):
    dark = mat("Dark", "3a2a22", 0.5)
    if who == "rosa":  # a sunflower on the hat
        c = Vector((-0.33, -0.43, 1.63))
        out = Vector((-0.62, -0.78, 0.12)).normalized()
        side = out.cross(Vector((0, 0, 1))).normalized()
        up = side.cross(out)
        petal = mat("Petal", "f2b632")
        for i in range(12):
            a = math.tau * i / 12
            d = side * math.cos(a) + up * math.sin(a)
            o = ball("Petal", c + d * 0.095, 0.05, petal, (1.25, 0.6, 0.35), 0.008)
            o.rotation_mode = "QUATERNION"
            from mathutils import Matrix
            o.rotation_quaternion = Matrix((d, out.cross(d), out)).transposed().to_quaternion()
        ball("Middle", c + out * 0.015, 0.068, mat("Seeds", "6b4028"), edge=0.008)
        for x in (-1, 1):
            tube("Tie", [(x * 0.4, 0.0, 1.5), (x * 0.52, -0.05, 1.2), (x * 0.3, -0.14, 0.84), (0.0, -0.24, 0.76)], 0.012, mat("Tie", "8a9a4a"), 0.006)
    if who == "walt":  # a big moustache and round glasses
        grey = mat("Tache", "e4dfd4")
        for x in (-1, 1):
            tube("Tache", [(0.0, -0.47, 1.075), (x * 0.07, -0.475, 1.07), (x * 0.14, -0.455, 1.02), (x * 0.2, -0.425, 1.045)], 0.036, grey, 0.01)
            bpy.ops.mesh.primitive_torus_add(location=(x * 0.165, -0.455, 1.15), rotation=(math.pi / 2, 0, x * 0.35), major_radius=0.125, minor_radius=0.011, major_segments=48, minor_segments=10)
            finish(bpy.context.object, mat("Wire", "8a6a3a", 0.35), 0)
        tube("Bridge", [(-0.05, -0.485, 1.17), (0, -0.495, 1.185), (0.05, -0.485, 1.17)], 0.01, mat("Wire2", "8a6a3a", 0.35), 0)
    if who == "dale":  # a short beard and an oil smudge
        beard = mat("Beard", "2f2119", 0.95)
        pts = []
        for i in range(13):
            a = math.radians(-74 + i * 148 / 12)
            pts.append((math.sin(a) * 0.43, -math.cos(a) * 0.36, 0.985 - 0.15 * math.cos(a) ** 2))
        tube("Beard", pts, 0.05, beard, 0.01)
        ball("Oil", (-0.27, -0.375, 1.085), 0.035, mat("Oil", "4a3a30"), (1.5, 0.35, 0.8), 0, (0, 0.4, -0.6))
    if who == "june":  # freckles
        fr = mat("Freckle", "c98a5c")
        for x in (-1, 1):
            for dx, dz in ((0.0, 0.0), (0.045, 0.022), (-0.035, 0.03)):
                px = x * 0.235 + dx
                ball("Freckle", (px, -math.sqrt(max(0.0, 0.452 ** 2 - px ** 2)) + 0.012, 1.085 + dz), 0.011, fr, edge=0)


def render(who):
    global LINE
    bpy.ops.wm.read_factory_settings(use_empty=True)
    k = KEEPERS[who]
    bpy.ops.import_scene.gltf(filepath=os.path.join(ROOT, "game", "assets", "characters", "chibi_a.glb"))
    LINE = outline_mat()
    for o in list(bpy.data.objects):
        n = o.name
        gone = n in ("CH_A_brim", "CH_A_crown")
        if n.startswith("CH_AF" if k["hair"] == "M" else "CH_AM"):
            gone = True
        if n.startswith("CH_A_") and o.type == "MESH" and any(m and m.name == "A_straw" for m in o.data.materials):
            gone = True
        # the red band round the old straw hat
        if o.type == "MESH" and n.startswith("CH_A_") and any(m and m.name == "A_red" for m in o.data.materials) and "scarf" not in n:
            gone = True
        if gone:
            bpy.data.objects.remove(o, do_unlink=True)
    for m in bpy.data.materials:
        if m.name in k:
            m.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = lin(k[m.name])
    for o in bpy.data.objects:
        if o.type == "MESH":
            for s in o.material_slots:
                if s.material and s.material.name == "CH_outline":
                    s.material = LINE
    hat(*k["hat"])
    extras(who, k)
    sc = bpy.context.scene
    cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
    sc.collection.objects.link(cam)
    cam.data.lens = 124
    look = Vector((0.0, 0.0, 1.33))
    cam.location = look + Vector((-2.05, -6.1, 0.55))
    cam.rotation_euler = (look - cam.location).to_track_quat("-Z", "Y").to_euler()
    sc.camera = cam
    for name, at, power, size, col in (("Key", (-3.2, -4.2, 4.6), 420, 2.6, "fff2dc"), ("Fill", (3.6, -3.4, 2.0), 130, 3.5, "e4eeff"), ("Rim", (1.8, 3.8, 3.8), 200, 2.0, "ffe6c0")):
        l = bpy.data.lights.new(name, "AREA")
        l.energy, l.size, l.color = power, size, lin(col)[:3]
        lo = bpy.data.objects.new(name, l)
        lo.location = at
        lo.rotation_euler = (look - lo.location).to_track_quat("-Z", "Y").to_euler()
        sc.collection.objects.link(lo)
    sc.world = bpy.data.worlds.new("W")
    sc.world.use_nodes = True
    sc.world.node_tree.nodes["Background"].inputs[0].default_value = lin("fff4e2")
    sc.world.node_tree.nodes["Background"].inputs[1].default_value = 0.55
    sc.render.engine = "CYCLES"
    sc.cycles.samples = 96
    sc.cycles.use_denoising = True
    sc.cycles.transparent_max_bounces = 48
    sc.view_settings.view_transform = "Standard"
    sc.render.film_transparent = True
    sc.render.resolution_x = sc.render.resolution_y = SIZE * 2
    sc.render.resolution_percentage = 100
    big = os.path.join(OUT, "_%s_big.png" % who)
    sc.render.filepath = big
    bpy.ops.render.render(write_still=True)
    im = bpy.data.images.load(big)
    im.scale(SIZE, SIZE)
    im.filepath_raw = os.path.join(OUT, "portrait_%s.png" % who)
    im.file_format = "PNG"
    im.save()
    os.remove(big)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for w in [a for a in ARGS if a in KEEPERS] or list(KEEPERS):
        render(w)
