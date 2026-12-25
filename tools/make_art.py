"""Pocket Acres: our own models (trees, houses, tractor, small props), built in code.

Run in a fresh Blender (5.x), in the background:
    blender -b --factory-startup --python tools/make_art.py -- [names...] [--preview] [--save]
Writes game/assets/art/<name>.glb for each model; --preview also renders
renders/art_models/<name>.png; --save writes blender/pocket_acres_art.blend.
Everything here is made by us (no outside assets), so it is ours to ship.

Material names matter: the game swaps them for its own (see FarmPieces.art_material):
  Bark, leafsGreen, leafsDark  -> tree colours (the seasons recolour the leaves)
  Wall (paintable boards), WallPlaster (paintable plaster), Trim, Roof, RoofDark, Stone,
  Wood, WoodDark, Door, Glass, Metal, Red, Rubber, Hub, Seat, Brass, Paper...
"""
import bpy, bmesh, math, os, sys, random
from mathutils import Vector, Matrix, noise

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "game", "assets", "art")
PREV = os.path.join(ROOT, "renders", "art_models")

COLORS = {
    "Bark": "7a4e2e", "leafsGreen": "5fae3d", "leafsDark": "3f8a35",
    "Wall": "d9b98c", "WallPlaster": "f1e2c2", "Trim": "f6f0e4", "Roof": "6a5f57", "RoofDark": "4f4741",
    "Stone": "9c958c", "Wood": "b58a5e", "WoodDark": "7a5232", "Door": "b8432f", "Glass": "9fd3e8",
    "Metal": "8a8f96", "Red": "c8423a", "Rubber": "33302d", "Hub": "f2c94c", "Seat": "3a3a3a",
    "Brass": "e3c26a", "Paper": "fff6e0", "Green": "5f8a6a", "Pot": "b8643c", "Flower": "e86a8a",
    "Cream": "f3e6c8", "Blue": "3f6f8f", "Light": "fff3c4",
    "RoofBrown": "6d4c3d", "RoofRed": "a2483a", "Brick": "a0503a", "DoorDark": "6b3a2e",
    "Burlap": "c9a66b",
    "Coat": "a35f34", "CoatLight": "f3e7d3", "Mane": "3b2719", "Hoof": "35302c", "Muzzle": "6b4030", "Eye": "1d1714", "Pupil": "1d1714",
    "WearA": "f2c230", "WearB": "e0a81c", "WearC": "f6f2ea", "WearD": "7a5232",
    "Wool": "f5efe2", "Face": "3a3230", "Leather": "8a4f2a", "Blanket": "3f6f8f", "BlanketTrim": "f3e6c8",
    "TruckBody": "86aecb", "Chrome": "d9dcdf", "TailLight": "d8453a",
}


def hexcol(h):
    return tuple(int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)) + (1.0,)


def mat(name):
    m = bpy.data.materials.get(name)
    if m is None:
        m = bpy.data.materials.new(name)
        m.diffuse_color = hexcol(COLORS.get(name, "cccccc"))
        m.use_nodes = True
        bsdf = m.node_tree.nodes.get("Principled BSDF")
        if bsdf:
            c = hexcol(COLORS.get(name, "cccccc"))
            # sRGB -> linear for the shader input
            bsdf.inputs["Base Color"].default_value = tuple(x ** 2.2 for x in c[:3]) + (1.0,)
            bsdf.inputs["Roughness"].default_value = 0.85
    return m


# ---------------------------------------------------------------- mesh helpers
def link(obj, coll):
    coll.objects.link(obj)
    return obj


def mesh_obj(name, bm, coll, material, smooth=False):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    me.materials.append(mat(material))
    for p in me.polygons:
        p.use_smooth = smooth
    ob = bpy.data.objects.new(name, me)
    return link(ob, coll)


def box(coll, name, size, pos, material, rot=(0, 0, 0), bevel=0.0, segs=1):
    """A box (size x, y, z with z up), optionally bevelled, at pos."""
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=Vector(size), verts=bm.verts)
    if bevel > 0:
        bmesh.ops.bevel(bm, geom=bm.edges[:] + bm.verts[:], offset=min(bevel, min(size) * 0.45), segments=segs, affect="EDGES", profile=0.5)
    ob = mesh_obj(name, bm, coll, material, smooth=False)
    ob.location = pos
    ob.rotation_euler = rot
    return ob


def cyl(coll, name, r1, r2, h, pos, material, verts=12, rot=(0, 0, 0), smooth=True, bevel=0.0):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=verts, radius1=r1, radius2=r2, depth=h)
    if bevel > 0:
        caps = [e for e in bm.edges if not all(abs(v.co.z) < h * 0.49 for v in e.verts) and abs(e.verts[0].co.z - e.verts[1].co.z) < 1e-6 and abs(abs(e.verts[0].co.z) - h / 2) < 1e-6]
        bmesh.ops.bevel(bm, geom=caps, offset=bevel, segments=2, affect="EDGES", profile=0.5)
    ob = mesh_obj(name, bm, coll, material, smooth=smooth)
    ob.location = pos
    ob.rotation_euler = rot
    # keep flat caps from smoothing weirdly
    if smooth:
        me = ob.data
        for p in me.polygons:
            p.use_smooth = abs(p.normal.z) < 0.7
    return ob


def ball(coll, name, r, pos, material, sub=2, scale=(1, 1, 1)):
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=r)
    ob = mesh_obj(name, bm, coll, material, smooth=True)
    ob.location = pos
    ob.scale = scale
    return ob


def prism_roof(coll, name, width, depth, rise, thick, pos, material, overhang=0.18, gable_overhang=0.18, yaw=0.0):
    """A gable roof: two thick slabs meeting at a ridge along X. width = along the ridge,
    depth = across (eave to eave, before overhang), rise = ridge height above the eaves."""
    half = depth / 2.0 + overhang
    slope = math.atan2(rise, depth / 2.0)
    run = math.hypot(depth / 2.0, rise) + overhang / math.cos(slope)
    obs = []
    for side in (-1, 1):
        bm = bmesh.new()
        bmesh.ops.create_cube(bm, size=1.0)
        bmesh.ops.scale(bm, vec=Vector((width + gable_overhang * 2, run, thick)), verts=bm.verts)
        bmesh.ops.bevel(bm, geom=bm.edges[:], offset=0.02, segments=1, affect="EDGES")
        ob = mesh_obj("%s_%d" % (name, side), bm, coll, material)
        # slab centre: halfway down the slope from the ridge
        c = Vector((0, side * (run / 2.0) * math.cos(slope), rise - (run / 2.0) * math.sin(slope) + thick * 0.5))
        ob.location = Vector(pos) + c - Vector((0, side * (overhang / 2.0) * 0, 0))
        ob.rotation_euler = (side * -slope, 0, 0)
        obs.append(ob)
    return obs


def gable_wall(coll, name, width_y, rise, pos, material, thick=0.08, x_dir=True):
    """The triangle that fills the gable end (in the YZ plane), centred at pos (its base)."""
    bm = bmesh.new()
    hw = width_y / 2.0
    pts = [(-hw, 0), (hw, 0), (0, rise)]
    vs = []
    for x in (-thick / 2, thick / 2):
        for (y, z) in pts:
            vs.append(bm.verts.new((x, y, z)))
    bm.faces.new(vs[0:3][::-1])
    bm.faces.new(vs[3:6])
    for i in range(3):
        j = (i + 1) % 3
        bm.faces.new((vs[i], vs[j], vs[3 + j], vs[3 + i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    ob = mesh_obj(name, bm, coll, material)
    ob.location = pos
    return ob


def join(coll, objs, name):
    """Join objects into one (fewer nodes in the game)."""
    objs = [o for o in objs if o is not None]
    if not objs:
        return None
    ctx = bpy.context.copy()
    for o in bpy.context.view_layer.objects:
        o.select_set(False)
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    ob = bpy.context.view_layer.objects.active
    ob.name = name
    return ob


def new_coll(name):
    c = bpy.data.collections.get(name)
    if c:
        for o in list(c.objects):
            bpy.data.objects.remove(o, do_unlink=True)
    else:
        c = bpy.data.collections.new(name)
        bpy.context.scene.collection.children.link(c)
    return c


def apply_mods(ob):
    for o in bpy.context.view_layer.objects:
        o.select_set(False)
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    for m in list(ob.modifiers):
        bpy.ops.object.modifier_apply(modifier=m.name)


def empty(coll, name, pos):
    e = bpy.data.objects.new(name, None)
    e.location = pos
    return link(e, coll)


# ---------------------------------------------------------------- trees
def blob_crown(coll, name, balls, material, lump=0.05, seed=1, ratio=0.4, under="leafsDark"):
    """A soft leafy crown: metaballs melted together, a little lumpy, decimated.
    Faces looking down get the darker leaf material (a shaded underside)."""
    mb = bpy.data.metaballs.new(name + "_mb")
    mb.resolution = 0.045
    mb.render_resolution = 0.045
    mb.threshold = 0.9
    for (p, r) in balls:
        e = mb.elements.new()
        e.co = p
        e.radius = r
        e.stiffness = 2.6
    mo = bpy.data.objects.new(name + "_mbo", mb)
    coll.objects.link(mo)
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(mo.evaluated_get(dg))
    bpy.data.objects.remove(mo, do_unlink=True)
    bpy.data.metaballs.remove(mb)
    ob = bpy.data.objects.new(name, me)
    coll.objects.link(ob)
    random.seed(seed)
    off = Vector((random.random() * 50, random.random() * 50, random.random() * 50))
    for v in me.vertices:
        n = noise.noise(v.co * 4.0 + off)
        v.co += v.normal * (n * lump)
    me.update()
    rm = ob.modifiers.new("dec", "DECIMATE")
    rm.ratio = ratio
    apply_mods(ob)
    me = ob.data
    me.materials.clear()
    me.materials.append(mat(material))
    if under:
        me.materials.append(mat(under))
    for p in me.polygons:
        p.use_smooth = True
        if under and p.normal.z < -0.45:
            p.material_index = 1
    return ob


def puff_balls(centre, radius, count, size, seed, squash=0.85, top_bias=0.25):
    """Balls spread over a sphere's surface (a cauliflower crown) plus a filler in the middle."""
    random.seed(seed)
    out = [(Vector(centre), radius * 1.08), (Vector(centre) + Vector((0, 0, radius * 0.35)), radius * 0.9)]
    golden = math.pi * (3 - math.sqrt(5))
    for i in range(count):
        y = 1 - (i + 0.5) / count * 2  # -1..1
        if y < -0.55:
            y = -0.55 + (y + 0.55) * 0.3  # fewer puffs underneath
        r = math.sqrt(max(0.0, 1 - y * y))
        a = golden * i + seed
        d = Vector((math.cos(a) * r, math.sin(a) * r, y * squash + top_bias * 0.2))
        p = Vector(centre) + d * radius * random.uniform(0.9, 1.05)
        out.append((p, size * random.uniform(0.85, 1.15)))
    return out


def trunk(coll, name, h, r0, r1, branches=(), seed=0):
    """A tapered trunk with a little root flare, plus branches [(height, yaw, length, tilt)]."""
    parts = []
    bm = bmesh.new()
    rings = 5
    segs = 8
    vs = []
    random.seed(seed)
    for i in range(rings + 1):
        t = i / rings
        z = t * h
        r = r0 + (r1 - r0) * t
        if i == 0:
            r *= 1.45
        elif i == 1:
            r *= 1.08
        ring = []
        lean = Vector((math.sin(seed) * 0.04, math.cos(seed) * 0.04, 0)) * t * t
        for k in range(segs):
            a = k / segs * math.tau
            rr = r * (1.0 + (0.12 if (i == 0 and k % 2 == 0) else 0.0))
            ring.append(bm.verts.new((math.cos(a) * rr + lean.x, math.sin(a) * rr + lean.y, z)))
        vs.append(ring)
    for i in range(rings):
        for k in range(segs):
            k2 = (k + 1) % segs
            bm.faces.new((vs[i][k], vs[i][k2], vs[i + 1][k2], vs[i + 1][k]))
    bm.faces.new(vs[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    parts.append(mesh_obj(name, bm, coll, "Bark", smooth=True))
    for (bh, yaw, ln, tilt) in branches:
        b = cyl(coll, name + "_br", r1 * 0.75, r1 * 0.35, ln, (0, 0, 0), "Bark", verts=6)
        d = Vector((math.cos(yaw) * math.sin(tilt), math.sin(yaw) * math.sin(tilt), math.cos(tilt)))
        b.rotation_mode = "QUATERNION"
        b.rotation_quaternion = Vector((0, 0, 1)).rotation_difference(d)
        b.location = Vector((0, 0, bh)) + d * ln * 0.5
        parts.append(b)
    return join(coll, parts, name)


def sphere_crown(coll, name, balls, seed, squash=0.88):
    """A crown of overlapping soft spheres (crisp creases where they meet); faces looking
    down get the darker leaf material."""
    random.seed(seed)
    parts = []
    for (p, r) in balls:
        b = ball(coll, "puff", r, p, "leafsGreen", sub=3, scale=(1, 1, squash))
        b.rotation_euler = (random.uniform(-0.3, 0.3), random.uniform(-0.3, 0.3), random.uniform(0, 6.28))
        parts.append(b)
    ob = join(coll, parts, name)
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    d = ob.modifiers.new("dec", "DECIMATE")
    d.ratio = 0.45
    apply_mods(ob)
    me = ob.data
    if len(me.materials) < 2:
        me.materials.append(mat("leafsDark"))
    for poly in me.polygons:
        poly.use_smooth = True
        poly.material_index = 1 if poly.normal.z < -0.35 else 0
    return ob


def tree_round(name, seed, tall=1.0, wide=1.0, puffs=7, size=0.36):
    c = new_coll(name)
    th = 0.9 * tall
    trunk(c, "Trunk", th + 0.3, 0.13, 0.075, branches=[(th * 0.75, 0.6 + seed, 0.4, 0.8), (th * 0.82, 3.4 + seed, 0.34, 0.75)], seed=seed)
    cz = th + 0.5 * tall
    random.seed(seed)
    balls = [((0, 0, cz + 0.08), 0.5 * wide), ((0.05, -0.03, cz + 0.4 * tall), 0.38 * wide)]
    for i in range(puffs):
        a = i / puffs * math.tau + random.uniform(-0.25, 0.25)
        d = random.uniform(0.36, 0.46) * wide
        up = random.uniform(-0.12, 0.22) * tall
        balls.append(((math.cos(a) * d, math.sin(a) * d, cz + up), size * wide * random.uniform(0.85, 1.1)))
    sphere_crown(c, "Crown", balls, seed)
    return c


def tree_poplar(name, seed):
    """A tall narrow tree (a poplar), good for windbreak rows."""
    c = new_coll(name)
    random.seed(seed)
    trunk(c, "Trunk", 0.8, 0.1, 0.06, seed=seed)
    balls = [(Vector((0, 0, 1.45)), 0.3)]
    for i in range(9):
        t = i / 8.0
        z = 0.85 + t * 1.45
        balls.append((Vector((0, 0, z)), 0.2 + 0.14 * math.sin(math.pi * (0.2 + t * 0.75))))
    for i in range(22):
        t = i / 21.0
        z = 0.9 + t * 1.4
        rr = 0.2 * math.sin(math.pi * (0.2 + t * 0.75)) + 0.03
        a = i * 2.4 + seed
        balls.append((Vector((math.cos(a) * rr, math.sin(a) * rr, z)), 0.17 + 0.09 * math.sin(math.pi * t)))
    blob_crown(c, "Crown", balls, "leafsGreen", seed=seed, lump=0.02)
    return c


def pine_tier(coll, name, r, h, z, seed, points=9, droop=0.08):
    """One tier of a pine: a cone whose rim is star-shaped with drooping tips."""
    random.seed(seed)
    bm = bmesh.new()
    top = bm.verts.new((0, 0, z + h))
    rim = []
    inner = []
    for k in range(points * 2):
        a = k / (points * 2) * math.tau + seed * 0.3
        tip = k % 2 == 0
        rr = r * (1.0 if tip else 0.78) * random.uniform(0.95, 1.05)
        zz = z - (droop if tip else 0.0)
        rim.append(bm.verts.new((math.cos(a) * rr, math.sin(a) * rr, zz)))
        inner.append(bm.verts.new((math.cos(a) * rr * 0.5, math.sin(a) * rr * 0.5, z + h * 0.08)))
    n = len(rim)
    mid = []
    for k in range(n):
        a = k / n * math.tau + seed * 0.3
        rr = r * 0.55 * (1.0 if k % 2 == 0 else 0.9)
        mid.append(bm.verts.new((math.cos(a) * rr, math.sin(a) * rr, z + h * 0.45)))
    for k in range(n):
        k2 = (k + 1) % n
        bm.faces.new((rim[k], rim[k2], mid[k2], mid[k]))
        bm.faces.new((mid[k], mid[k2], top))
        bm.faces.new((rim[k2], rim[k], inner[k], inner[k2]))
    bm.faces.new(inner[::-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return mesh_obj(name, bm, coll, "leafsDark", smooth=False)


def tree_pine(name, seed):
    c = new_coll(name)
    trunk(c, "Trunk", 0.7, 0.11, 0.07, seed=seed)
    tiers = []
    spec = [(0.66, 0.62, 0.5), (0.53, 0.56, 0.95), (0.4, 0.52, 1.36), (0.26, 0.46, 1.72)]
    for i, (r, h, z) in enumerate(spec):
        tiers.append(pine_tier(c, "Tier%d" % i, r, h, z, seed + i))
    crown = join(c, tiers, "Crown")
    # The tiers are the darker green; the season colours handle the rest.
    return c


BUILDERS = {}
SIZES = {"tractor": 2.4, "wheelbarrow": 1.5, "truck": 3.0, "mailbox": 1.4, "dock": 1.3}


def builder(name):
    def deco(fn):
        BUILDERS[name] = fn
        return fn
    return deco


# ---------------------------------------------------------------- house parts
# Blender: Z up, the front of a building faces -Y (Godot +Z after export).
def Rz(yaw):
    return Matrix.Rotation(yaw, 4, "Z")


def at(base, yaw, local):
    return Vector(base) + (Rz(yaw) @ Vector(local).to_4d()).to_3d()


def pbox(c, name, size, base, yaw, local, material, bevel=0.0, extra_rot=(0, 0, 0)):
    return box(c, name, size, at(base, yaw, local), material, rot=(extra_rot[0], extra_rot[1], yaw + extra_rot[2]), bevel=bevel)


def window(c, base, yaw, w, h, shutters=None, flowers=False, cross=True):
    """A window on a wall: base is the point on the wall surface (its centre), yaw turns the
    wall's outward direction from -Y."""
    parts = []
    parts.append(pbox(c, "wf", (w + 0.12, 0.07, h + 0.12), base, yaw, (0, -0.02, 0), "Trim", bevel=0.015))
    parts.append(pbox(c, "wg", (w, 0.05, h), base, yaw, (0, -0.04, 0), "Glass"))
    if cross:
        parts.append(pbox(c, "wm", (0.035, 0.04, h), base, yaw, (0, -0.07, 0), "Trim"))
        parts.append(pbox(c, "wn", (w, 0.04, 0.035), base, yaw, (0, -0.07, 0), "Trim"))
    parts.append(pbox(c, "ws", (w + 0.22, 0.12, 0.05), base, yaw, (0, -0.07, -h / 2 - 0.07), "Trim", bevel=0.012))
    if shutters:
        for sx in (-1, 1):
            parts.append(pbox(c, "wsh", (w * 0.42, 0.035, h + 0.06), base, yaw, (sx * (w / 2 + w * 0.21 + 0.07), -0.025, 0), shutters, bevel=0.01))
    if flowers:
        parts.append(pbox(c, "fb", (w + 0.1, 0.14, 0.11), base, yaw, (0, -0.12, -h / 2 - 0.16), "WoodDark", bevel=0.015))
        cols = ["Flower", "Hub", "Trim", "Flower", "Blue"]
        for k in range(5):
            x = -w / 2 + 0.02 + k * (w - 0.04) / 4
            parts.append(ball(c, "fl", 0.05, at(base, yaw, (x, -0.13, -h / 2 - 0.08)), cols[k], sub=1))
            parts.append(ball(c, "lf", 0.06, at(base, yaw, (x + 0.04, -0.12, -h / 2 - 0.1)), "leafsGreen", sub=1))
    return parts


def door(c, base, yaw, w, h, colour="Door", transom=False):
    parts = []
    parts.append(pbox(c, "df", (w + 0.14, 0.07, h + 0.07), base, yaw, (0, -0.02, 0.035), "Trim", bevel=0.015))
    parts.append(pbox(c, "dp", (w, 0.07, h), base, yaw, (0, -0.045, 0), colour, bevel=0.01))
    for z in (-h * 0.22, h * 0.2):
        parts.append(pbox(c, "dpan", (w * 0.7, 0.03, h * 0.3), base, yaw, (0, -0.08, z), colour, bevel=0.01))
    parts.append(ball(c, "knob", 0.03, at(base, yaw, (w * 0.32, -0.1, 0)), "Brass", sub=1))
    if transom:
        parts.append(pbox(c, "dt", (w, 0.05, 0.16), base, yaw, (0, -0.04, h / 2 + 0.12), "Glass"))
        parts.append(pbox(c, "dtf", (w + 0.14, 0.07, 0.04), base, yaw, (0, -0.02, h / 2 + 0.22), "Trim"))
    return parts


def gable_roof(c, W, D, z_e, rise, overhang=0.22, gable=0.16, thick=0.1, roof="Roof", fascia="WoodDark", y0=0.0):
    """Ridge along X over walls W x D (centred at y0) whose tops are at z_e."""
    slope = math.atan2(rise, D / 2.0)
    L = math.hypot(D / 2.0, rise) + overhang / math.cos(slope)
    parts = []
    ridge = Vector((0, y0, z_e + rise))
    for s in (-1, 1):
        down = Vector((0, s * math.cos(slope), -math.sin(slope)))
        nrm = Vector((0, s * math.sin(slope), math.cos(slope)))
        ctr = ridge + down * (L / 2.0) + nrm * (thick / 2.0)
        parts.append(box(c, "roof", (W + gable * 2, L, thick), ctr, roof, rot=(-s * slope, 0, 0), bevel=0.025))
        # a darker board under the shingles, peeking out at the edges
        parts.append(box(c, "fascia", (W + gable * 2 + 0.04, L + 0.03, 0.045), ctr - nrm * (thick / 2.0 + 0.012) + down * 0.012, fascia, rot=(-s * slope, 0, 0)))
    parts.append(box(c, "ridge", (W + gable * 2 + 0.06, 0.12, 0.09), ridge + Vector((0, 0, thick + 0.01)), roof, bevel=0.03))
    # the triangle under the roof (gable ends)
    bm = bmesh.new()
    hw = D / 2.0
    vs = []
    for x in (-W / 2.0, W / 2.0):
        for (y, z) in ((-hw, 0), (hw, 0), (0, rise)):
            vs.append(bm.verts.new((x, y + y0, z + z_e)))
    bm.faces.new((vs[0], vs[1], vs[2]))
    bm.faces.new((vs[3], vs[5], vs[4]))
    for i in range(3):
        j = (i + 1) % 3
        bm.faces.new((vs[i], vs[3 + i], vs[3 + j], vs[j]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    parts.append(mesh_obj("gable", bm, c, "Wall"))
    return parts


def chimney(c, x, y, z0, z1, w=0.36, d=0.38, stone="Stone"):
    parts = [box(c, "ch", (w, d, z1 - z0), (x, y, (z0 + z1) / 2.0), stone, bevel=0.03)]
    parts.append(box(c, "chc", (w + 0.1, d + 0.1, 0.09), (x, y, z1 + 0.02), "RoofDark", bevel=0.02))
    empty(c, "ChimneyTop", (x, y, z1 + 0.12))
    return parts


def house_shell(c, W, D, H, y0=0.0, plinth=0.2, wall="Wall"):
    parts = [box(c, "plinth", (W + 0.16, D + 0.16, plinth), (0, y0, plinth / 2.0), "Stone", bevel=0.04)]
    parts.append(box(c, "walls", (W, D, H), (0, y0, plinth + H / 2.0), wall))
    for sx in (-1, 1):
        for sy in (-1, 1):
            parts.append(box(c, "corner", (0.1, 0.1, H + 0.02), (sx * W / 2.0, y0 + sy * D / 2.0, plinth + H / 2.0), "Trim", bevel=0.015))
    # a trim board along the top of the walls
    parts.append(box(c, "topband", (W + 0.06, D + 0.06, 0.07), (0, y0, plinth + H - 0.02), "Trim"))
    return parts


def porch_posts(c, xs, y, z0, z1, material="Trim"):
    return [box(c, "post", (0.09, 0.09, z1 - z0), (x, y, (z0 + z1) / 2.0), material, bevel=0.015) for x in xs]


def railing(c, x0, x1, y, z, material="Trim", gap=0.13):
    parts = [box(c, "rail", (x1 - x0, 0.06, 0.05), ((x0 + x1) / 2.0, y, z), material, bevel=0.01)]
    n = max(1, int((x1 - x0) / gap))
    for k in range(n):
        x = x0 + (k + 0.5) * (x1 - x0) / n
        parts.append(box(c, "bal", (0.03, 0.03, z - 0.18), (x, y, (z + 0.18) / 2.0 - 0.0), material))
    return parts


def finish(c, parts, name):
    """Join everything (each material stays its own surface) into one mesh."""
    ob = join(c, parts, name)
    return ob


# ---------------------------------------------------------------- houses
@builder("house_cabin")
def _cabin():
    c = new_coll("house_cabin")
    W, D, H, pl = 2.3, 1.9, 1.2, 0.2
    ze = pl + H
    P = house_shell(c, W, D, H, plinth=pl)
    P += gable_roof(c, W, D, ze, 0.78, roof="Roof")
    front = -D / 2.0
    P += door(c, (0, front, pl + 0.44), 0, 0.52, 0.86)
    for x in (-0.72, 0.72):
        P += window(c, (x, front, 0.95), 0, 0.44, 0.42, flowers=True)
    P += window(c, (W / 2.0, 0.0, 0.95), math.pi / 2, 0.4, 0.42)
    P += window(c, (0.4, D / 2.0, 0.95), math.pi, 0.4, 0.42)
    # A little canopy over the door on two brackets, and a step.
    P.append(box(c, "canopy", (0.9, 0.42, 0.06), (0, front - 0.2, 1.2), "Roof", rot=(math.radians(-18), 0, 0), bevel=0.015))
    P.append(box(c, "canopyb", (0.94, 0.44, 0.03), (0, front - 0.2, 1.165), "WoodDark", rot=(math.radians(-18), 0, 0)))
    for x in (-0.38, 0.38):
        P.append(box(c, "brk", (0.05, 0.3, 0.05), (x, front - 0.12, 1.06), "WoodDark", rot=(math.radians(-45), 0, 0)))
    P.append(box(c, "step", (0.84, 0.42, 0.13), (0, front - 0.24, 0.065), "Wood", bevel=0.02))
    # Stone chimney up the left gable end.
    P += chimney(c, -W / 2.0 - 0.17, 0.25, 0.0, ze + 1.05, 0.38, 0.44)
    finish(c, P, "Cabin")
    return c


@builder("house_cottage")
def _cottage():
    c = new_coll("house_cottage")
    W, D, H, pl, y0 = 2.5, 1.85, 1.25, 0.2, 0.1
    ze = pl + H
    P = house_shell(c, W, D, H, y0=y0, plinth=pl, wall="WallPlaster")
    P += gable_roof(c, W, D, ze, 1.02, roof="RoofBrown", y0=y0)
    # gable_roof's triangle uses Wall; make the cottage's plaster too
    P[-1].data.materials[0] = mat("WallPlaster")
    front = y0 - D / 2.0
    P += door(c, (-0.4, front, pl + 0.44), 0, 0.5, 0.86, colour="Blue")
    # Bay window to the right of the door, with its own little roof and a flower box.
    P.append(box(c, "bay", (0.86, 0.24, 0.7), (0.5, front - 0.12, 0.85), "WallPlaster", bevel=0.02))
    P.append(box(c, "bayroof", (0.98, 0.34, 0.07), (0.5, front - 0.15, 1.24), "RoofBrown", rot=(math.radians(-18), 0, 0), bevel=0.015))
    P += window(c, (0.5, front - 0.24, 0.87), 0, 0.62, 0.44, flowers=True)
    # Dormer on the front slope.
    slope = math.atan2(1.02, D / 2.0)
    dy = front + 0.55
    dz = ze + math.tan(slope) * 0.55
    P.append(box(c, "dormer", (0.6, 0.6, 0.46), (0.45, dy + 0.02, dz + 0.1), "WallPlaster", bevel=0.01))
    ds = math.radians(40)
    dl = 0.36 / math.cos(ds) + 0.06
    for s2 in (-1, 1):
        down = Vector((s2 * math.cos(ds), 0, -math.sin(ds)))
        nrm = Vector((s2 * math.sin(ds), 0, math.cos(ds)))
        ridge = Vector((0.45, dy - 0.02, dz + 0.33 + 0.3))
        P.append(box(c, "droof", (dl, 0.72, 0.05), ridge + down * dl / 2 + nrm * 0.025, "RoofBrown", rot=(0, s2 * ds, 0), bevel=0.012))
    bm = bmesh.new()
    tri = [bm.verts.new((0.45 + x, dy - 0.28, dz + 0.33 + zz)) for (x, zz) in ((-0.3, 0), (0.3, 0), (0, 0.27))]
    bm.faces.new(tri)
    P.append(mesh_obj("dgable", bm, c, "WallPlaster"))
    P += window(c, (0.45, dy - 0.28, dz + 0.12), 0, 0.28, 0.26)
    # Porch: deck, posts and a sloping roof the full width.
    P.append(box(c, "deck", (2.62, 0.6, 0.1), (0, front - 0.3, 0.1), "Wood", bevel=0.02))
    P.append(box(c, "pstep", (0.7, 0.3, 0.07), (-0.4, front - 0.7, 0.035), "Wood", bevel=0.015))
    P += porch_posts(c, (-1.22, 1.22), front - 0.55, 0.15, 1.2)
    P.append(box(c, "proof", (2.74, 0.72, 0.07), (0, front - 0.32, 1.28), "RoofBrown", rot=(math.radians(-16), 0, 0), bevel=0.02))
    P.append(box(c, "proofb", (2.78, 0.74, 0.03), (0, front - 0.32, 1.24), "WoodDark", rot=(math.radians(-16), 0, 0)))
    for sx in (1, -1):
        P += window(c, (sx * W / 2.0, y0, 0.95), sx * math.pi / 2, 0.42, 0.44, shutters="Green")
    for x in (-0.6, 0.6):
        P += window(c, (x, y0 + D / 2.0, 0.95), math.pi, 0.42, 0.44, shutters="Green")
    P += chimney(c, -0.8, y0 + 0.45, ze - 0.2, ze + 1.35, 0.38, 0.38)
    finish(c, P, "Cottage")
    return c


@builder("house_farmhouse")
def _farmhouse():
    c = new_coll("house_farmhouse")
    W, D, H, pl, y0 = 2.55, 1.8, 2.25, 0.2, 0.2
    ze = pl + H
    P = house_shell(c, W, D, H, y0=y0, plinth=pl)
    P.append(box(c, "belt", (W + 0.06, D + 0.06, 0.07), (0, y0, pl + 1.12), "Trim"))
    P += gable_roof(c, W, D, ze, 0.95, roof="RoofRed", y0=y0)
    front = y0 - D / 2.0
    P += door(c, (0, front, pl + 0.47), 0, 0.52, 0.9, colour="DoorDark", transom=True)
    for x in (-0.8, 0.8):
        P += window(c, (x, front, 0.82), 0, 0.4, 0.55, shutters="Blue")
    for x in (-0.8, 0.0, 0.8):
        P += window(c, (x, front, 1.9), 0, 0.36, 0.5, shutters="Blue")
    for sx in (1, -1):
        for z in (0.82, 1.9):
            P += window(c, (sx * W / 2.0, y0, z), sx * math.pi / 2, 0.38, 0.5)
    for x in (-0.8, 0.8):
        for z in (0.82, 1.9):
            P += window(c, (x, y0 + D / 2.0, z), math.pi, 0.38, 0.5, shutters="Blue")
    # The long front porch: deck, posts, railings either side of the steps, a roof.
    py = front - 0.37
    P.append(box(c, "deck", (2.72, 0.74, 0.13), (0, py, 0.14), "Wood", bevel=0.02))
    P.append(box(c, "pstep", (0.72, 0.3, 0.08), (0, py - 0.5, 0.04), "Wood", bevel=0.015))
    P += porch_posts(c, (-1.3, -0.4, 0.4, 1.3), py - 0.3, 0.2, 1.28)
    P += railing(c, -1.28, -0.42, py - 0.3, 0.56)
    P += railing(c, 0.42, 1.28, py - 0.3, 0.56)
    P.append(box(c, "proof", (2.86, 0.86, 0.07), (0, py - 0.05, 1.36), "RoofRed", rot=(math.radians(-14), 0, 0), bevel=0.02))
    P.append(box(c, "proofb", (2.9, 0.88, 0.03), (0, py - 0.05, 1.32), "WoodDark", rot=(math.radians(-14), 0, 0)))
    # A rocking chair and a potted plant on the porch.
    P.append(box(c, "chair", (0.26, 0.26, 0.05), (-0.85, py + 0.05, 0.42), "WoodDark", bevel=0.01))
    P.append(box(c, "chairb", (0.26, 0.05, 0.34), (-0.85, py + 0.17, 0.6), "WoodDark", bevel=0.01))
    P.append(box(c, "rocker", (0.05, 0.36, 0.04), (-0.96, py + 0.05, 0.24), "WoodDark", rot=(0.15, 0, 0)))
    P.append(box(c, "rocker", (0.05, 0.36, 0.04), (-0.74, py + 0.05, 0.24), "WoodDark", rot=(0.15, 0, 0)))
    P.append(cyl(c, "pot", 0.1, 0.08, 0.16, (0.85, py + 0.05, 0.28), "Pot", verts=10))
    P.append(ball(c, "plant", 0.13, (0.85, py + 0.05, 0.43), "leafsGreen", sub=2))
    for x in (-0.8, 0.8):
        P += chimney(c, x, y0 + 0.4, ze, ze + 1.15, 0.3, 0.3, stone="Brick")
    finish(c, P, "Farmhouse")
    return c


# ---------------------------------------------------------------- vehicles & props
def tyre(c, name, r, w, pos, hub_r, hub="Hub"):
    t = cyl(c, name, r, r, w, pos, "Rubber", verts=16, rot=(math.pi / 2, 0, 0))
    bev = t.modifiers.new("b", "BEVEL")
    bev.width = r * 0.28
    bev.segments = 3
    bev.limit_method = "ANGLE"
    apply_mods(t)
    for p in t.data.polygons:
        p.use_smooth = True
    h = cyl(c, name + "_hub", hub_r, hub_r, w + 0.02, pos, hub, verts=12, rot=(math.pi / 2, 0, 0))
    cap = cyl(c, name + "_cap", hub_r * 0.4, hub_r * 0.4, w + 0.05, pos, "Metal", verts=8, rot=(math.pi / 2, 0, 0))
    return [t, h, cap]


def fender(c, r, w, pos, material):
    """A half-round mudguard over a wheel (axis along Y)."""
    bm = bmesh.new()
    segs = 10
    outer = []
    inner = []
    for i in range(segs + 1):
        a = math.pi * i / segs
        for (lst, rr) in ((outer, r + 0.06), (inner, r)):
            lst.append((bm.verts.new((math.cos(a) * rr, -w / 2, math.sin(a) * rr)), bm.verts.new((math.cos(a) * rr, w / 2, math.sin(a) * rr))))
    for i in range(segs):
        o0, o1, i0, i1 = outer[i], outer[i + 1], inner[i], inner[i + 1]
        bm.faces.new((o0[0], o1[0], o1[1], o0[1]))
        bm.faces.new((i0[1], i1[1], i1[0], i0[0]))
        bm.faces.new((o0[0], i0[0], i1[0], o1[0]))
        bm.faces.new((o1[1], i1[1], i0[1], o0[1]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    ob = mesh_obj("fender", bm, c, material, smooth=True)
    ob.location = pos
    return ob


@builder("tractor")
def _tractor():
    """Local +X is forward (the game turns it). Seat at about (-0.25, 0, 0.7)."""
    c = new_coll("tractor")
    P = []
    P.append(box(c, "frame", (1.02, 0.3, 0.16), (0.08, 0, 0.36), "Rubber", bevel=0.04))
    P.append(box(c, "hood", (0.66, 0.4, 0.36), (0.36, 0, 0.62), "Red", bevel=0.1, segs=3))
    P.append(box(c, "hoodtop", (0.6, 0.3, 0.04), (0.36, 0, 0.81), "Red", bevel=0.015))
    P.append(box(c, "grille", (0.06, 0.32, 0.28), (0.7, 0, 0.6), "Metal", bevel=0.02))
    for k in range(4):
        P.append(box(c, "slat", (0.07, 0.28, 0.02), (0.72, 0, 0.5 + k * 0.065), "RoofDark"))
    for y in (-0.13, 0.13):
        P.append(ball(c, "lamp", 0.05, (0.7, y, 0.72), "Light", sub=2))
    P.append(cyl(c, "exhaust", 0.035, 0.035, 0.44, (0.46, -0.12, 0.98), "Rubber", verts=8))
    P.append(cyl(c, "excap", 0.05, 0.045, 0.06, (0.46, -0.12, 1.2), "Metal", verts=8))
    P.append(box(c, "cab", (0.42, 0.46, 0.16), (-0.18, 0, 0.55), "Red", bevel=0.05, segs=2))
    P.append(box(c, "seat", (0.26, 0.3, 0.07), (-0.25, 0, 0.67), "Seat", bevel=0.03, segs=2))
    P.append(box(c, "back", (0.07, 0.3, 0.24), (-0.38, 0, 0.8), "Seat", bevel=0.03, segs=2))
    col = cyl(c, "column", 0.018, 0.018, 0.3, (0.08, 0, 0.78), "Rubber", verts=6, rot=(0, math.radians(-50), 0))
    P.append(col)
    P.append(cyl(c, "steer", 0.1, 0.1, 0.025, (0.0, 0, 0.9), "Rubber", verts=14, rot=(0, math.radians(-40), 0)))
    for s in (-1, 1):
        P += tyre(c, "rear", 0.32, 0.17, (-0.25, s * 0.37, 0.32), 0.15)
        P.append(fender(c, 0.34, 0.21, (-0.25, s * 0.37, 0.32), "Red"))
        P += tyre(c, "front", 0.17, 0.11, (0.5, s * 0.27, 0.17), 0.08)
    finish(c, P, "Tractor")
    return c


def rod(c, name, a, b, r, material, verts=8):
    """A round bar from point a to point b."""
    a, b = Vector(a), Vector(b)
    d = b - a
    ob = cyl(c, name, r, r, d.length, (a + b) / 2.0, material, verts=verts)
    ob.rotation_euler = d.to_track_quat("Z", "Y").to_euler()
    return ob


def tub(c, name, top, bottom, z0, z1, material, wall=0.025, front_lean=0.0, bevel=0.03):
    """An open tub (a wheelbarrow tray): top = (x0, x1, half_y) of the rim, bottom = the same
    for the floor; front_lean pushes the top of the +X end forward. Hollow, with a thick rim."""
    bm = bmesh.new()
    def ring(x0, x1, hy, z):
        return [bm.verts.new((x0, -hy, z)), bm.verts.new((x1, -hy, z)), bm.verts.new((x1, hy, z)), bm.verts.new((x0, hy, z))]
    b = ring(bottom[0], bottom[1], bottom[2], z0)
    t = ring(top[0], top[1] + front_lean, top[2], z1)
    bm.faces.new(list(reversed(b)))
    for i in range(4):
        j = (i + 1) % 4
        bm.faces.new((b[i], b[j], t[j], t[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    ob = mesh_obj(name, bm, c, material, smooth=True)
    sol = ob.modifiers.new("s", "SOLIDIFY")
    sol.thickness = wall
    sol.offset = -1.0
    bev = ob.modifiers.new("b", "BEVEL")
    bev.width = bevel
    bev.segments = 3
    bev.limit_method = "ANGLE"
    apply_mods(ob)
    for p in ob.data.polygons:
        p.use_smooth = True
    return ob


@builder("wheelbarrow")
def _barrow():
    """Wheel at +X, handles at -X; the tub's floor is at about z 0.36, its rim at 0.56, middle x 0.
    A red steel tub with a rolled rim on a wooden frame: the two handles run under the tub to
    the wheel's axle, a pair of steel legs at the back, a chunky tyre in a steel fork (rework, 8e)."""
    c = new_coll("wheelbarrow")
    P = []
    # Tub: narrow deep floor, wide rim, the front leaning out over the wheel.
    P.append(tub(c, "tray", (-0.27, 0.22, 0.23), (-0.17, 0.12, 0.14), 0.34, 0.55, "Red", wall=0.022, front_lean=0.07))
    # Rolled rim: a round bar all the way round the top edge.
    rim = [(-0.27, -0.23), (0.29, -0.23), (0.29, 0.23), (-0.27, 0.23)]
    for i in range(4):
        (x0, y0), (x1, y1) = rim[i], rim[(i + 1) % 4]
        P.append(rod(c, "rim", (x0, y0, 0.555), (x1, y1, 0.555), 0.018, "Red", verts=8))
        P.append(ball(c, "rimc", 0.018, (x0, y0, 0.555), "Red", sub=1))
    # Handles: grip at the back, down under the tub to the axle.
    axle = (0.36, 0.0, 0.17)
    for s in (-1, 1):
        a = (-0.7, s * 0.21, 0.45)
        b = (0.36, s * 0.065, 0.17)
        P.append(rod(c, "handle", a, b, 0.026, "Wood", verts=8))
        g0 = Vector(a) + (Vector(b) - Vector(a)).normalized() * 0.15
        P.append(rod(c, "grip", (a[0] - 0.02, a[1], a[2] + 0.005), tuple(g0), 0.034, "WoodDark", verts=10))
        # Steel leg: from the handle down to a foot, slightly splayed.
        top = Vector(a) + (Vector(b) - Vector(a)) * 0.36
        P.append(rod(c, "leg", tuple(top), (top.x - 0.02, s * 0.2, 0.02), 0.017, "Metal", verts=6))
        P.append(box(c, "foot", (0.09, 0.05, 0.02), (top.x - 0.02, s * 0.2, 0.012), "Rubber", bevel=0.006))
        # Brace from the front of the tub down to the fork.
        P.append(rod(c, "brace", (0.24, s * 0.13, 0.4), (0.35, s * 0.07, 0.19), 0.012, "Metal", verts=6))
        # Cleats holding the tub onto the handles.
        P.append(box(c, "cleat", (0.05, 0.06, 0.03), (-0.13, s * 0.15, 0.33), "Metal", bevel=0.008))
    P.append(rod(c, "stay", (top.x - 0.02, -0.2, 0.1), (top.x - 0.02, 0.2, 0.1), 0.012, "Metal", verts=6))
    P.append(rod(c, "crossbar", (-0.2, -0.17, 0.32), (-0.2, 0.17, 0.32), 0.02, "Wood", verts=6))
    P += tyre(c, "wheel", 0.165, 0.085, axle, 0.07, hub="Metal")
    P.append(rod(c, "axle", (0.36, -0.075, 0.17), (0.36, 0.075, 0.17), 0.016, "Metal", verts=6))
    finish(c, P, "Wheelbarrow")
    return c


@builder("truck")
def _truck():
    """Our own farm pickup (8e), replacing the old boxy one. +X is forward, the bed at -X.
    Same footprint as before: x -1.0..1.13, bed floor top at z 0.55 (the game stacks crates
    there, bed centre (-0.5, 0, 0.55)), bed sides up to z 0.75. A rounded 1950s step-side:
    swooping front wings with the headlamps on them, a cream roof, chrome grille and bumpers,
    a wooden bed floor and rear wings outside the bed. "TruckBody" is the paintable colour."""
    c = new_coll("truck")
    P = []
    B = "TruckBody"
    # Chassis and running gear.
    P.append(box(c, "frame", (1.95, 0.5, 0.12), (0.04, 0, 0.3), "Rubber", bevel=0.03))
    for x in (0.7, -0.58):
        for s in (-1, 1):
            P += tyre(c, "tyre", 0.21, 0.15, (x, s * 0.4, 0.21), 0.11, hub="Cream")
    # Front wings: half-round over the wheels, flowing back into the running boards.
    for s in (-1, 1):
        f = fender(c, 0.23, 0.2, (0.7, s * 0.4, 0.21), B)
        P.append(f)
        P.append(box(c, "wingtop", (0.34, 0.2, 0.1), (0.62, s * 0.4, 0.42), B, bevel=0.045, segs=3))
        P.append(box(c, "board", (0.62, 0.17, 0.035), (0.13, s * 0.42, 0.25), "Rubber", bevel=0.012))
        rf = fender(c, 0.23, 0.18, (-0.58, s * 0.47, 0.21), B)
        P.append(rf)
        # Headlamp in a chrome bucket on top of the wing.
        P.append(cyl(c, "lampcup", 0.075, 0.06, 0.07, (0.86, s * 0.37, 0.5), "Chrome", verts=14, rot=(0, math.pi / 2, 0)))
        P.append(ball(c, "lamp", 0.062, (0.895, s * 0.37, 0.5), "Light", sub=2, scale=(0.55, 1, 1)))
        # Tail lights.
        P.append(ball(c, "tail", 0.04, (-1.0, s * 0.39, 0.64), "TailLight", sub=1, scale=(0.6, 1, 1.3)))
        # Mirror.
        P.append(rod(c, "mirrorarm", (0.42, s * 0.33, 0.78), (0.42, s * 0.42, 0.84), 0.008, "Chrome", verts=4))
        P.append(box(c, "mirror", (0.02, 0.06, 0.07), (0.42, s * 0.43, 0.86), "Chrome", bevel=0.01))
    # Bonnet: a rounded hump between the wings.
    P.append(box(c, "bonnet", (0.6, 0.56, 0.3), (0.78, 0, 0.57), B, bevel=0.11, segs=4))
    P.append(box(c, "ridge", (0.56, 0.05, 0.03), (0.8, 0, 0.72), "Chrome", bevel=0.012))
    P.append(box(c, "grille", (0.05, 0.36, 0.22), (1.08, 0, 0.52), "Chrome", bevel=0.03, segs=2))
    for k in range(4):
        P.append(box(c, "slat", (0.02, 0.3, 0.018), (1.105, 0, 0.45 + k * 0.045), "RoofDark"))
    P.append(box(c, "bumper", (0.09, 0.9, 0.08), (1.13, 0, 0.3), "Chrome", bevel=0.035, segs=2))
    P.append(box(c, "rbumper", (0.08, 0.86, 0.07), (-1.04, 0, 0.32), "Chrome", bevel=0.03, segs=2))
    # Cab: a rounded box, cream roof on top, glass all round.
    P.append(box(c, "cab", (0.52, 0.68, 0.44), (0.23, 0, 0.66), B, bevel=0.07, segs=3))
    P.append(box(c, "cabupper", (0.44, 0.64, 0.24), (0.22, 0, 0.93), "Cream", bevel=0.06, segs=3))
    P.append(box(c, "roof", (0.5, 0.68, 0.07), (0.21, 0, 1.03), "Cream", bevel=0.035, segs=3))
    ws = box(c, "windscreen", (0.03, 0.54, 0.17), (0.445, 0, 0.93), "Glass", bevel=0.01)
    ws.rotation_euler = (0, math.radians(-10), 0)
    P.append(ws)
    P.append(box(c, "backglass", (0.03, 0.4, 0.13), (-0.005, 0, 0.94), "Glass", bevel=0.01))
    for s in (-1, 1):
        P.append(box(c, "sideglass", (0.3, 0.03, 0.15), (0.22, s * 0.322, 0.93), "Glass", bevel=0.01))
        P.append(box(c, "handle", (0.06, 0.02, 0.015), (0.1, s * 0.345, 0.74), "Chrome"))
        P.append(box(c, "beltline", (0.5, 0.012, 0.02), (0.23, s * 0.342, 0.81), "Chrome"))
    # Bed: wooden floor, body-coloured sides with a cream cap, a tailgate with a chrome latch.
    P.append(box(c, "bedfloor", (1.0, 0.78, 0.06), (-0.5, 0, 0.52), "Wood", bevel=0.01))
    for s in (-1, 1):
        P.append(box(c, "bedside", (1.02, 0.05, 0.22), (-0.5, s * 0.41, 0.64), B, bevel=0.018))
        P.append(box(c, "bedcap", (1.04, 0.07, 0.025), (-0.5, s * 0.41, 0.755), "Cream", bevel=0.01))
        for x in (-0.98, -0.02):
            P.append(box(c, "stakepocket", (0.04, 0.075, 0.06), (x, s * 0.41, 0.72), "RoofDark"))
    P.append(box(c, "bedfront", (0.05, 0.86, 0.24), (-0.005, 0, 0.64), B, bevel=0.018))
    P.append(box(c, "tailgate", (0.05, 0.86, 0.22), (-1.0, 0, 0.64), B, bevel=0.018))
    P.append(box(c, "latch", (0.02, 0.12, 0.03), (-1.03, 0, 0.7), "Chrome"))
    finish(c, P, "Truck")
    return c


@builder("mailbox")
def _mailbox():
    """A country mailbox on a post: opening at -X... the game turns it to face the lane."""
    c = new_coll("mailbox")
    P = [box(c, "post", (0.08, 0.08, 0.72), (0, 0, 0.36), "WoodDark", bevel=0.012)]
    P.append(box(c, "arm", (0.12, 0.2, 0.05), (0, 0, 0.7), "WoodDark", bevel=0.01))
    # the box: a half-round top on a squarer bottom, axis along Y
    bm = bmesh.new()
    segs = 10
    L = 0.34
    ring = []
    for i in range(segs + 1):
        a = math.pi * i / segs
        ring.append((math.cos(a) * 0.1, 0.06 + math.sin(a) * 0.1))
    prof = [(0.1, 0.0)] + ring + [(-0.1, 0.0)]
    vs0 = [bm.verts.new((x, -L / 2, z)) for (x, z) in prof]
    vs1 = [bm.verts.new((x, L / 2, z)) for (x, z) in prof]
    n = len(prof)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((vs0[i], vs0[j], vs1[j], vs1[i]))
    bm.faces.new(vs0[::-1])
    bm.faces.new(vs1)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mb = mesh_obj("mbox", bm, c, "Red", smooth=True)
    mb.location = (0, 0, 0.73)
    P.append(mb)
    P.append(box(c, "flag", (0.02, 0.05, 0.18), (0.115, 0.06, 0.9), "Hub"))
    P.append(box(c, "flagt", (0.02, 0.1, 0.06), (0.115, 0.1, 0.97), "Hub"))
    P.append(box(c, "doorh", (0.03, 0.02, 0.03), (0, -0.18, 0.82), "Metal"))
    finish(c, P, "Mailbox")
    return c


@builder("dock")
def _dock():
    """A little wooden fishing dock (build-8b). The shore end is at the origin and the deck runs
    out along +X; the deck top is at z = 0.14 (the pond's water is at about 0.03 in the game).
    The far left post stands tall with a rope on it: the rowboat ties up beside it (+Y side)."""
    c = new_coll("dock")
    L, W, top, th = 0.78, 0.36, 0.14, 0.035
    rng = random.Random(8)
    P = []
    # deck planks across the dock, a little uneven
    n = 7
    pw = L / n
    for i in range(n):
        x = pw * (i + 0.5)
        P.append(box(c, "plank%d" % i, (pw - 0.016, W + rng.uniform(-0.02, 0.02), th),
                     (x, rng.uniform(-0.01, 0.01), top - th / 2 + rng.uniform(-0.004, 0.004)), "Wood",
                     rot=(0, 0, rng.uniform(-0.03, 0.03)), bevel=0.005))
    # two stringers under the planks
    for y in (-W / 2 + 0.05, W / 2 - 0.05):
        P.append(box(c, "stringer", (L, 0.05, 0.05), (L / 2, y, top - th - 0.025), "WoodDark", bevel=0.006))
    # posts down into the water (the near pair is short, on the bank)
    for (x, y, z1) in ((0.05, -W / 2 + 0.03, top), (0.05, W / 2 - 0.03, top),
                       (L * 0.55, -W / 2 + 0.03, top), (L * 0.55, W / 2 - 0.03, top),
                       (L - 0.04, -W / 2 + 0.03, top + 0.04), (L - 0.04, W / 2 - 0.03, top + 0.16)):
        P.append(cyl(c, "post", 0.03, 0.03, z1 + 0.12, (x, y, (z1 - 0.12) / 2), "WoodDark", verts=8))
    # rope wound round the tall mooring post
    for k in range(3):
        P.append(cyl(c, "rope%d" % k, 0.038, 0.038, 0.018, (L - 0.04, W / 2 - 0.03, top + 0.06 + k * 0.022), "Burlap", verts=10))
    # a bait bucket and a little tackle box
    P.append(cyl(c, "bucket", 0.04, 0.05, 0.08, (L * 0.72, -0.08, top + 0.04), "Metal", verts=12))
    P.append(box(c, "tackle", (0.12, 0.07, 0.05), (L * 0.35, -0.1, top + 0.025), "Red", bevel=0.008))
    finish(c, P, "Dock")
    return c


# ---------------------------------------------------------------- hand tools (build-7m)
# Held in the farmer's right hand. The grip is at the origin, the shaft runs along +Z and the
# working end faces -Y (the farmer's front in the game). Sizes are in metres for the ~1.2 m
# farmer, a little chunky so they read from the game camera. The Metal parts take the
# copper / iron colour when the tool is upgraded.
TOOL_R = 0.02


def shaft(c, z0, z1, r=TOOL_R, material="Wood", y=0.0):
    return cyl(c, "shaft", r, r, z1 - z0, (0, y, (z0 + z1) / 2.0), material, verts=8)


def arc_blade(c, name, centre, r, a0, a1, width, thick, material, segs=10, taper=(1.0, 0.2)):
    """A flat curved blade in the YZ plane, extruded along X: the arc of radius r around
    centre (y, z) from angle a0 to a1 (degrees; 0 = +Y, 90 = +Z), inner edge width inside it;
    the width tapers from taper[0] to taper[1] along the arc (a pointed tip)."""
    bm = bmesh.new()
    rows = []
    for i in range(segs + 1):
        t = i / segs
        a = math.radians(a0 + (a1 - a0) * t)
        w = width * (taper[0] + (taper[1] - taper[0]) * t)
        row = []
        for rr in (r, r - w):
            y = centre[0] + rr * math.cos(a)
            z = centre[1] + rr * math.sin(a)
            row.append((bm.verts.new((-thick / 2, y, z)), bm.verts.new((thick / 2, y, z))))
        rows.append(row)
    for i in range(segs):
        (o0, o1), (n0, n1) = rows[i]
        (p0, p1), (m0, m1) = rows[i + 1]
        bm.faces.new((o0, p0, m0, n0))
        bm.faces.new((o1, n1, m1, p1))
        bm.faces.new((o0, o1, p1, p0))
        bm.faces.new((n0, m0, m1, n1))
    for i in (0, segs):
        (o0, o1), (n0, n1) = rows[i]
        bm.faces.new((o0, n0, n1, o1))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return mesh_obj(name, bm, c, material)


@builder("tool_hoe")
def _tool_hoe():
    """Blade down: the farmer leans on it, the blade just in front of the feet."""
    c = new_coll("tool_hoe")
    P = [shaft(c, -0.2, 0.34)]
    P.append(cyl(c, "cap", 0.026, 0.026, 0.03, (0, 0, 0.345), "WoodDark", verts=8))
    P.append(cyl(c, "collar", 0.027, 0.027, 0.05, (0, 0, -0.19), "Metal", verts=8))
    P.append(box(c, "neck", (0.026, 0.07, 0.026), (0, -0.03, -0.215), "Metal"))
    P.append(box(c, "blade", (0.15, 0.014, 0.1), (0, -0.07, -0.25), "Metal", rot=(math.radians(-18), 0, 0), bevel=0.005))
    finish(c, P, "Hoe")
    return c, 1.0


@builder("tool_can")
def _tool_can():
    """Hangs from the hand by its top handle; the spout points forward."""
    c = new_coll("tool_can")
    P = [cyl(c, "body", 0.085, 0.08, 0.14, (0, 0.01, -0.14), "Green", verts=14, bevel=0.012)]
    P.append(cyl(c, "rim", 0.06, 0.06, 0.02, (0, 0.03, -0.065), "Green", verts=12))
    P.append(box(c, "grip", (0.026, 0.13, 0.026), (0, 0.015, 0.0), "Green", bevel=0.008))
    P.append(box(c, "post_f", (0.022, 0.022, 0.07), (0, -0.045, -0.035), "Green"))
    P.append(box(c, "post_b", (0.022, 0.022, 0.07), (0, 0.075, -0.035), "Green"))
    a = math.radians(55)
    L = 0.17
    base = Vector((0, -0.055, -0.17))
    tip = base + Vector((0, -math.sin(a), math.cos(a))) * L
    P.append(cyl(c, "spout", 0.016, 0.011, L, tuple((base + tip) / 2), "Green", verts=8, rot=(a, 0, 0)))
    P.append(cyl(c, "rose", 0.016, 0.028, 0.035, tuple(tip), "Brass", verts=10, rot=(a, 0, 0)))
    P.append(cyl(c, "band", 0.088, 0.088, 0.02, (0, 0.01, -0.19), "Metal", verts=14))
    finish(c, P, "WateringCan")
    return c, 1.0


@builder("tool_seeds")
def _tool_seeds():
    """A small burlap seed sack held by its tied neck."""
    c = new_coll("tool_seeds")
    P = [ball(c, "sack", 0.075, (0, 0, -0.12), "Burlap", sub=2, scale=(1.0, 0.85, 1.15))]
    P.append(cyl(c, "neck", 0.03, 0.022, 0.05, (0, 0, -0.03), "Burlap", verts=8))
    P.append(cyl(c, "tie", 0.026, 0.026, 0.016, (0, 0, -0.035), "WoodDark", verts=8))
    P.append(cyl(c, "tuft", 0.018, 0.034, 0.03, (0, 0, 0.005), "Burlap", verts=8))
    finish(c, P, "SeedBag")
    return c, 1.0


@builder("tool_sickle")
def _tool_sickle():
    """Short handle, the hooked blade on top curling forward."""
    c = new_coll("tool_sickle")
    P = [shaft(c, -0.08, 0.07, r=0.022)]
    P.append(cyl(c, "ferrule", 0.025, 0.025, 0.02, (0, 0, 0.075), "Metal", verts=8))
    P.append(arc_blade(c, "blade", (-0.075, 0.08), 0.08, 0, 165, 0.035, 0.012, "Metal", segs=12))
    finish(c, P, "Sickle")
    return c, 1.0


@builder("tool_scythe")
def _tool_scythe():
    """A long snath with a side grip; the blade on top sweeps forward."""
    c = new_coll("tool_scythe")
    P = [shaft(c, -0.18, 0.62, r=0.018)]
    P.append(box(c, "nib", (0.02, 0.09, 0.02), (0, -0.045, 0.24), "WoodDark", bevel=0.006))
    P.append(cyl(c, "collar", 0.024, 0.024, 0.03, (0, 0, 0.6), "Metal", verts=8))
    P.append(arc_blade(c, "blade", (0.0, 0.2), 0.42, 90, 128, 0.05, 0.01, "Metal", segs=12))
    finish(c, P, "Scythe")
    return c, 1.4


def loft(c, name, rings, material, smooth=True):
    """A closed skin through rings of points (each ring the same length)."""
    bm = bmesh.new()
    vs = [[bm.verts.new(p) for p in r] for r in rings]
    n = len(rings[0])
    for a, b in zip(vs, vs[1:]):
        for k in range(n):
            bm.faces.new((a[k], a[(k + 1) % n], b[(k + 1) % n], b[k]))
    bm.faces.new(list(reversed(vs[0])))
    bm.faces.new(vs[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return mesh_obj(name, bm, c, material, smooth)


@builder("tool_axe")
def _tool_axe():
    """build-9a: a proper felling axe. Head up, the blade faces forward (-Y): a curved handle with a
    flared foot, a red head that narrows and then flares into a wide, bright cutting edge."""
    c = new_coll("tool_axe")
    # Handle: (z, y, half width x, half depth y); it sweeps forward a little and flares at the foot.
    S = 1.22 # a size up: it has to read from the game's camera
    prof = [(-0.125, 0.030, 0.019, 0.032), (-0.112, 0.026, 0.023, 0.036), (-0.085, 0.014, 0.019, 0.026), (-0.03, 0.000, 0.018, 0.023),
            (0.06, -0.006, 0.018, 0.023), (0.15, -0.003, 0.018, 0.023), (0.24, 0.002, 0.018, 0.024), (0.350, 0.004, 0.017, 0.024), (0.360, 0.004, 0.013, 0.019)]
    P = [loft(c, "handle", [[(S * w * math.cos(a * math.tau / 10), S * (y + d * math.sin(a * math.tau / 10)), S * z) for a in range(10)] for z, y, w, d in prof], "Burlap")]
    # Head: slices from the poll (back) to the edge: (y, z bottom, z top, half thickness).
    head = [(0.060, 0.262, 0.338, 0.024), (0.050, 0.254, 0.346, 0.030), (0.022, 0.252, 0.346, 0.034), (-0.018, 0.254, 0.344, 0.032),
            (-0.045, 0.244, 0.350, 0.024), (-0.072, 0.222, 0.366, 0.017)]
    edge = [(-0.072, 0.222, 0.366, 0.0172), (-0.105, 0.190, 0.386, 0.011), (-0.135, 0.166, 0.400, 0.006), (-0.152, 0.156, 0.406, 0.0015)]

    def slices(rows, bulge=0.0):
        out = []
        for k, (y, z0, z1, w) in enumerate(rows):
            ring = []
            zs = [z0 + (z1 - z0) * s / 4 for s in range(5)]
            curve = [0.0, 0.72, 1.0, 0.72, 0.0] # the edge is a curve, not a straight line
            f = bulge * k / max(1, len(rows) - 1)
            ring += [(S * w, S * (y - f * curve[s]), S * z) for s, z in enumerate(zs)]
            ring += [(-S * w, S * (y - f * curve[4 - s]), S * z) for s, z in enumerate(reversed(zs))]
            out.append(ring)
        return out
    P.append(loft(c, "head", slices(head), "Red", smooth=False))
    P.append(loft(c, "edge", slices(edge, 0.022), "Chrome", smooth=False))
    finish(c, P, "Axe")
    return c, 1.0


@builder("tool_pickaxe")
def _tool_pickaxe():
    """Head up: a curved pick, points forward and back."""
    c = new_coll("tool_pickaxe")
    P = [shaft(c, -0.06, 0.35, r=0.019)]
    for a1 in (35, 145):
        P.append(arc_blade(c, "pick", (0.0, 0.13), 0.22, 90, a1, 0.045, 0.024, "Metal", segs=8, taper=(1.0, 0.25)))
    finish(c, P, "Pickaxe")
    return c, 1.0


@builder("tool_shovel")
def _tool_shovel():
    """Blade down, a T grip on top."""
    c = new_coll("tool_shovel")
    P = [shaft(c, -0.2, 0.3)]
    P.append(box(c, "grip", (0.09, 0.026, 0.026), (0, 0, 0.31), "WoodDark", bevel=0.008))
    P.append(cyl(c, "collar", 0.024, 0.03, 0.06, (0, 0, -0.21), "Metal", verts=8))
    P.append(box(c, "blade", (0.12, 0.014, 0.13), (0, -0.012, -0.3), "Metal", rot=(math.radians(-8), 0, 0), bevel=0.012))
    P.append(cyl(c, "tip", 0.06, 0.06, 0.014, (0, -0.02, -0.365), "Metal", verts=12, rot=(math.radians(82), 0, 0)))
    finish(c, P, "Shovel")
    return c, 1.0


# ---------------------------------------------------------------- export & preview
@builder("granary")
def _granary():
    """build-9c: a tall red timber grain store on stone feet: board-and-batten walls, a brown
    shingle roof with a loading hatch, a chute, and sacks of grain by the door."""
    c = new_coll("granary")
    W, D, H, z0 = 2.2, 1.7, 1.25, 0.3
    P = []
    for x in (-0.95, 0.0, 0.95):
        for y in (-0.7, 0.7):
            P.append(cyl(c, "foot", 0.15, 0.1, z0 - 0.04, (x, y, (z0 - 0.04) / 2), "Stone", verts=10))
            P.append(cyl(c, "cap", 0.17, 0.17, 0.05, (x, y, z0 - 0.04), "Stone", verts=10))
    P.append(box(c, "floor", (W + 0.14, D + 0.14, 0.09), (0, 0, z0 + 0.03), "WoodDark", bevel=0.02))
    P.append(box(c, "walls", (W, D, H), (0, 0, z0 + 0.07 + H / 2), "Wall"))
    zb = z0 + 0.07
    for k in range(9):                       # battens
        x = -W / 2 + 0.14 + k * (W - 0.28) / 8
        for sy in (-1, 1):
            if sy < 0 and abs(x) < 0.34:
                continue
            P.append(box(c, "bat", (0.045, 0.03, H), (x, sy * (D / 2 + 0.01), zb + H / 2), "Wall"))
    for k in range(6):
        y = -D / 2 + 0.16 + k * (D - 0.32) / 5
        for sx in (-1, 1):
            P.append(box(c, "bat", (0.03, 0.045, H), (sx * (W / 2 + 0.01), y, zb + H / 2), "Wall"))
    for sx in (-1, 1):
        for sy in (-1, 1):
            P.append(box(c, "corner", (0.11, 0.11, H + 0.02), (sx * W / 2, sy * D / 2, zb + H / 2), "Trim", bevel=0.015))
    P += gable_roof(c, W, D, zb + H, 0.72, overhang=0.2, gable=0.18, roof="RoofBrown")
    # the door, with a white cross like the barn's, and a step
    f = -D / 2
    P.append(box(c, "dw", (0.66, 0.05, 0.98), (0, f - 0.02, zb + 0.5), "Trim", bevel=0.01))
    P.append(box(c, "dr", (0.54, 0.05, 0.88), (0, f - 0.045, zb + 0.47), "WoodDark", bevel=0.01))
    for s in (-1, 1):
        P.append(box(c, "dx", (0.05, 0.03, 0.98), (0, f - 0.08, zb + 0.47), "Trim", rot=(0, s * 0.52, 0)))
    P.append(box(c, "step", (0.7, 0.26, 0.12), (0, f - 0.2, 0.06), "Stone", bevel=0.02))
    P.append(box(c, "step2", (0.62, 0.16, 0.12), (0, f - 0.12, 0.18), "Stone", bevel=0.02))
    # a round vent and a wheat sheaf sign in the gable ends
    for sx in (-1, 1):
        P.append(cyl(c, "vent", 0.17, 0.17, 0.05, (sx * (W / 2 + 0.01), 0, zb + H + 0.2), "Trim", verts=18, rot=(0, math.pi / 2, 0)))
        P.append(cyl(c, "ventd", 0.12, 0.12, 0.06, (sx * (W / 2 + 0.02), 0, zb + H + 0.2), "WoodDark", verts=18, rot=(0, math.pi / 2, 0)))
    # a cupola on the ridge with its own little roof
    zr = zb + H + 0.72
    P.append(box(c, "cup", (0.42, 0.36, 0.34), (0, 0, zr + 0.2), "Trim", bevel=0.015))
    for sx in (-1, 1):
        P.append(box(c, "cupv", (0.03, 0.22, 0.18), (sx * 0.215, 0, zr + 0.22), "WoodDark"))
    for sy in (-1, 1):
        P.append(box(c, "cupv", (0.26, 0.03, 0.18), (0, sy * 0.185, zr + 0.22), "WoodDark"))
    P.append(cyl(c, "cupr", 0.36, 0.02, 0.26, (0, 0, zr + 0.49), "RoofBrown", verts=4, rot=(0, 0, math.pi / 4), smooth=False))
    P.append(rod(c, "vane", (0, 0, zr + 0.6), (0, 0, zr + 0.86), 0.013, "Metal"))
    P.append(box(c, "vanea", (0.26, 0.015, 0.03), (0.02, 0, zr + 0.8), "Brass"))
    # the grain chute on the right side, over a trough
    P.append(box(c, "chh", (0.12, 0.42, 0.3), (W / 2 + 0.05, 0.1, zb + 0.78), "Metal", bevel=0.02))
    P.append(box(c, "ch", (0.5, 0.26, 0.05), (W / 2 + 0.24, 0.1, zb + 0.56), "Metal", rot=(0, 0.85, 0)))
    for sy in (-1, 1):
        P.append(box(c, "chs", (0.5, 0.03, 0.11), (W / 2 + 0.26, 0.1 + sy * 0.13, zb + 0.6), "Metal", rot=(0, 0.85, 0)))
    # sacks, one open with grain showing
    for (x, y, s, a) in ((-0.62, f - 0.24, 1.0, 0.2), (-0.88, f - 0.2, 0.92, -0.3), (-0.75, f - 0.2, 0.85, 0.9)):
        z = 0.15 * s if s > 0.9 else 0.4
        P.append(ball(c, "sack", 0.16 * s, (x, y, z), "Burlap", sub=2, scale=(1.0, 0.8, 1.05)))
        P.append(cyl(c, "tie", 0.045 * s, 0.075 * s, 0.09, (x, y, z + 0.18 * s), "Burlap", verts=8))
    P.append(cyl(c, "bin", 0.17, 0.2, 0.28, (0.72, f - 0.22, 0.14), "Wood", verts=14))
    P.append(cyl(c, "binr", 0.205, 0.205, 0.03, (0.72, f - 0.22, 0.2), "Metal", verts=14))
    P.append(ball(c, "grain", 0.17, (0.72, f - 0.22, 0.26), "Hub", sub=2, scale=(1, 1, 0.45)))
    finish(c, P, "Granary")
    return c, 4.2


# ---------------------------------------------------------------- build-9d: machines
@builder("m_churn")
def _m_churn():
    """Butter churn: a barrel on a cradle with a crank, a milk can beside it."""
    c = new_coll("m_churn")
    P = []
    for sx in (-1, 1):
        for sy in (-1, 1):
            P.append(rod(c, "leg", (sx * 0.27, sy * 0.24, 0.0), (sx * 0.25, 0, 0.56), 0.03, "WoodDark"))
        P.append(box(c, "foot", (0.07, 0.6, 0.05), (sx * 0.27, 0, 0.03), "WoodDark", bevel=0.012))
    P.append(cyl(c, "barrel", 0.24, 0.24, 0.42, (0, 0, 0.56), "Wood", verts=18, rot=(0, math.pi / 2, 0), bevel=0.02))
    for x in (-0.15, 0.0, 0.15):
        P.append(cyl(c, "hoop", 0.25, 0.25, 0.03, (x, 0, 0.56), "Metal", verts=18, rot=(0, math.pi / 2, 0)))
    P.append(box(c, "lid", (0.16, 0.16, 0.05), (0, 0, 0.81), "WoodDark", bevel=0.015))
    P.append(ball(c, "lidk", 0.03, (0, 0, 0.85), "Brass"))
    P.append(rod(c, "axle", (0.2, 0, 0.56), (0.36, 0, 0.56), 0.02, "Metal"))
    P.append(rod(c, "crank", (0.35, 0, 0.56), (0.35, -0.02, 0.74), 0.018, "Metal"))
    P.append(rod(c, "grip", (0.35, -0.02, 0.74), (0.45, -0.02, 0.74), 0.024, "Red"))
    x, y = -0.3, -0.34
    P.append(cyl(c, "can", 0.1, 0.1, 0.22, (x, y, 0.11), "Chrome", verts=16, bevel=0.012))
    P.append(cyl(c, "canr", 0.1, 0.055, 0.08, (x, y, 0.26), "Chrome", verts=16))
    P.append(cyl(c, "cann", 0.065, 0.065, 0.06, (x, y, 0.32), "Chrome", verts=16, bevel=0.01))
    P.append(box(c, "dish", (0.24, 0.17, 0.03), (0.2, -0.36, 0.05), "Trim", bevel=0.01))
    P.append(box(c, "butter", (0.15, 0.09, 0.07), (0.2, -0.36, 0.1), "Hub", bevel=0.015))
    finish(c, P, "Churn")
    return c, 1.9


@builder("m_oilpress")
def _m_oilpress():
    """Oil press: a screw press in a timber frame over a tub, a spout into a bottle, sunflowers."""
    c = new_coll("m_oilpress")
    P = [box(c, "base", (0.78, 0.56, 0.12), (0, 0, 0.06), "WoodDark", bevel=0.02)]
    for sx in (-1, 1):
        P.append(box(c, "post", (0.1, 0.12, 0.98), (sx * 0.32, 0, 0.58), "Wood", bevel=0.015))
    P.append(box(c, "beam", (0.86, 0.16, 0.13), (0, 0, 1.06), "Wood", bevel=0.02))
    P.append(cyl(c, "tub", 0.23, 0.21, 0.3, (0, 0, 0.3), "Wood", verts=18))
    for z in (0.2, 0.4):
        P.append(cyl(c, "hoop", 0.235, 0.235, 0.03, (0, 0, z), "Metal", verts=18))
    P.append(cyl(c, "plate", 0.19, 0.19, 0.06, (0, 0, 0.5), "WoodDark", verts=18))
    P.append(cyl(c, "screw", 0.045, 0.045, 0.72, (0, 0, 0.88), "Metal", verts=12))
    for k in range(9):
        P.append(cyl(c, "thread", 0.058, 0.058, 0.015, (0, 0, 0.6 + k * 0.045), "Metal", verts=12))
    P.append(rod(c, "bar", (-0.3, 0.06, 1.24), (0.3, -0.06, 1.24), 0.024, "Wood"))
    for s in (-1, 1):
        P.append(ball(c, "barb", 0.042, (s * 0.31, -s * 0.062, 1.24), "Red"))
    P.append(box(c, "spout", (0.07, 0.16, 0.035), (0, -0.28, 0.2), "Metal", rot=(0.35, 0, 0)))
    P.append(cyl(c, "bot", 0.055, 0.055, 0.13, (0.0, -0.39, 0.07), "Hub", verts=12, bevel=0.012))
    P.append(cyl(c, "botn", 0.022, 0.022, 0.06, (0.0, -0.39, 0.16), "Hub", verts=10))
    P.append(cyl(c, "cork", 0.024, 0.024, 0.025, (0.0, -0.39, 0.2), "Wood", verts=10))
    for (x, y, z, r) in ((0.3, -0.37, 0.1, 0.09), (0.18, -0.4, 0.07, 0.07)):
        P.append(cyl(c, "sfp", r * 1.5, r * 1.5, 0.02, (x, y, z), "Hub", verts=12, rot=(0.9, 0.2, 0)))
        P.append(cyl(c, "sfc", r * 0.8, r * 0.8, 0.045, (x, y - 0.005, z + 0.005), "WoodDark", verts=12, rot=(0.9, 0.2, 0)))
    finish(c, P, "OilPress")
    return c, 2.3


@builder("m_hive")
def _m_hive():
    """Beehive: three painted boxes with a gabled lid on a stand, and a straw skep beside it."""
    c = new_coll("m_hive")
    P = []
    for sx in (-1, 1):
        for sy in (-1, 1):
            P.append(box(c, "leg", (0.05, 0.05, 0.2), (0.05 + sx * 0.17, 0.06 + sy * 0.14, 0.1), "WoodDark"))
    P.append(box(c, "stand", (0.46, 0.44, 0.04), (0.05, 0.04, 0.21), "WoodDark", bevel=0.01))
    P.append(box(c, "land", (0.3, 0.1, 0.025), (0.05, -0.21, 0.22), "Wood", bevel=0.008))
    for k, m in enumerate(("Trim", "Hub", "Trim")):
        P.append(box(c, "bx", (0.4, 0.34, 0.165), (0.05, 0.06, 0.315 + k * 0.17), m, bevel=0.012))
        P.append(box(c, "hnd", (0.12, 0.02, 0.03), (0.05, -0.115, 0.335 + k * 0.17), "WoodDark"))
    P.append(box(c, "slot", (0.2, 0.02, 0.03), (0.05, -0.115, 0.25), "RoofDark"))
    z = 0.745
    for s in (-1, 1):
        P.append(box(c, "roof", (0.5, 0.27, 0.035), (0.05, 0.06 + s * 0.105, z + 0.045), "Blue", rot=(-s * 0.42, 0, 0), bevel=0.01))
    P.append(box(c, "roofi", (0.4, 0.3, 0.06), (0.05, 0.06, z - 0.005), "Trim"))
    x, y = -0.3, -0.18
    for k in range(7):
        a = k / 7.0
        r = 0.17 * math.cos(a * 1.45)
        P.append(cyl(c, "skep", r + 0.006, r - 0.01, 0.042, (x, y, 0.03 + k * 0.036), "Burlap" if k % 2 else "Hub", verts=18, bevel=0.012))
    P.append(cyl(c, "skd", 0.03, 0.03, 0.02, (x, y - 0.165, 0.05), "RoofDark", verts=10, rot=(math.pi / 2, 0, 0)))
    for k, (bx, by, bz) in enumerate(((-0.12, -0.3, 0.5), (0.3, -0.26, 0.62), (0.12, -0.33, 0.33), (-0.32, -0.28, 0.42))):
        P.append(ball(c, "bee", 0.024, (bx, by, bz), "Hub", sub=1, scale=(1.4, 1, 1)))
        P.append(ball(c, "beeb", 0.0245, (bx + 0.008, by, bz), "RoofDark", sub=1, scale=(0.45, 1.05, 1.05)))
        P.append(ball(c, "beew", 0.02, (bx, by, bz + 0.026), "Trim", sub=1, scale=(0.7, 1.6, 0.3)))
    finish(c, P, "Hive")
    return c, 1.8


@builder("m_ciderpress")
def _m_cider():
    """Cider press: a slatted basket of apples under a screw, a tray, a bucket, a crate."""
    c = new_coll("m_ciderpress")
    P = []
    for sx in (-1, 1):
        for sy in (-1, 1):
            P.append(box(c, "leg", (0.06, 0.06, 0.34), (sx * 0.26, sy * 0.2, 0.17), "WoodDark", bevel=0.01))
        P.append(box(c, "up", (0.07, 0.08, 0.72), (sx * 0.28, 0, 0.7), "Wood", bevel=0.012))
    P.append(box(c, "tray", (0.68, 0.52, 0.07), (0, 0, 0.36), "Wood", bevel=0.015))
    P.append(box(c, "beam", (0.74, 0.12, 0.1), (0, 0, 1.08), "Wood", bevel=0.015))
    for k in range(16):
        a = 2 * math.pi * k / 16
        P.append(box(c, "slat", (0.055, 0.02, 0.3), (math.cos(a) * 0.19, math.sin(a) * 0.19, 0.55), "Wood", rot=(0, 0, a + math.pi / 2)))
    for z in (0.46, 0.64):
        P.append(cyl(c, "hoop", 0.207, 0.207, 0.025, (0, 0, z), "Metal", verts=20))
    P.append(cyl(c, "pulp", 0.175, 0.175, 0.24, (0, 0, 0.53), "Red", verts=16))
    for k in range(7):
        a = 2 * math.pi * k / 6
        r = 0.11 if k < 6 else 0
        P.append(ball(c, "apple", 0.062, (math.cos(a) * r, math.sin(a) * r, 0.68), "Red"))
    P.append(cyl(c, "screw", 0.035, 0.035, 0.44, (0, 0, 1.0), "Metal", verts=12))
    P.append(cyl(c, "plate", 0.15, 0.15, 0.04, (0, 0, 0.78), "WoodDark", verts=18))
    P.append(rod(c, "bar", (-0.24, 0, 1.23), (0.24, 0, 1.23), 0.022, "Wood"))
    P.append(box(c, "lip", (0.1, 0.12, 0.025), (0, -0.3, 0.33), "Wood", rot=(0.3, 0, 0)))
    P.append(cyl(c, "bucket", 0.085, 0.11, 0.17, (0, -0.37, 0.085), "Metal", verts=16))
    P.append(cyl(c, "juice", 0.1, 0.1, 0.01, (0, -0.37, 0.155), "Hub", verts=16))
    P.append(box(c, "crate", (0.24, 0.2, 0.13), (0.34, -0.33, 0.065), "WoodDark", bevel=0.01))
    for (dx, dy) in ((-0.06, -0.04), (0.05, -0.05), (0.0, 0.05), (0.07, 0.04), (-0.07, 0.05)):
        P.append(ball(c, "ap", 0.05, (0.34 + dx, -0.33 + dy, 0.145), "Red"))
    finish(c, P, "CiderPress")
    return c, 2.3


@builder("m_smokehouse")
def _m_smokehouse():
    """Smokehouse: a tall narrow timber hut on a stone base, vents, a stovepipe, fish on a line."""
    c = new_coll("m_smokehouse")
    W, D, H, pl = 1.05, 1.0, 1.25, 0.26
    P = [box(c, "plinth", (W + 0.14, D + 0.14, pl), (0, 0.1, pl / 2), "Stone", bevel=0.04)]
    P.append(box(c, "walls", (W, D, H), (0, 0.1, pl + H / 2), "WoodDark"))
    for k in range(7):
        P.append(box(c, "bd", (W + 0.03, D + 0.03, 0.03), (0, 0.1, pl + 0.1 + k * 0.175), "Wood"))
    for sx in (-1, 1):
        for sy in (-1, 1):
            P.append(box(c, "cor", (0.09, 0.09, H), (sx * W / 2, 0.1 + sy * D / 2, pl + H / 2), "Wood", bevel=0.012))
    P += gable_roof(c, W, D, pl + H, 0.42, overhang=0.16, gable=0.14, roof="RoofBrown", y0=0.1)
    f = 0.1 - D / 2
    P.append(box(c, "door", (0.46, 0.06, 0.9), (0, f - 0.03, pl + 0.48), "Wood", bevel=0.012))
    for z in (0.24, 0.74):
        P.append(box(c, "strap", (0.4, 0.03, 0.05), (-0.02, f - 0.07, pl + z), "Metal"))
    P.append(ball(c, "knob", 0.028, (0.16, f - 0.08, pl + 0.5), "Brass"))
    for k in range(3):
        P.append(box(c, "vent", (0.3, 0.03, 0.03), (0, f - 0.02, pl + H - 0.04 + k * 0.055), "RoofDark"))
    P.append(cyl(c, "pipe", 0.07, 0.07, 0.5, (0.26, 0.3, pl + H + 0.44), "Metal", verts=14))
    P.append(cyl(c, "cap", 0.12, 0.02, 0.09, (0.26, 0.3, pl + H + 0.76), "Metal", verts=14))
    empty(c, "ChimneyTop", (0.26, 0.3, pl + H + 0.84))
    # a drying rail with fish along the right side
    x = W / 2 + 0.22
    for y in (-0.36, 0.5):
        P.append(rod(c, "pole", (x, y, 0), (x, y, 0.92), 0.028, "Wood"))
    P.append(rod(c, "rail", (x, -0.42, 0.9), (x, 0.56, 0.9), 0.02, "Wood"))
    for k in range(4):
        y = -0.22 + k * 0.2
        P.append(rod(c, "str", (x, y, 0.9), (x, y, 0.78), 0.007, "Trim", verts=5))
        P.append(ball(c, "fish", 0.075, (x, y, 0.66), "Pot" if k % 2 else "Metal", scale=(0.4, 0.75, 1.6)))
        P.append(cyl(c, "tail", 0.055, 0.005, 0.08, (x, y, 0.52), "Pot" if k % 2 else "Metal", verts=4))
    for k in range(5):  # split logs by the door
        P.append(cyl(c, "log", 0.055, 0.055, 0.34, (-0.42 + (k % 3) * 0.115 + (k // 3) * 0.057, f - 0.24, 0.055 + (k // 3) * 0.1), "Bark", verts=9, rot=(math.pi / 2, 0, 0)))
        P.append(cyl(c, "loge", 0.043, 0.043, 0.345, (-0.42 + (k % 3) * 0.115 + (k // 3) * 0.057, f - 0.24, 0.055 + (k // 3) * 0.1), "Wood", verts=9, rot=(math.pi / 2, 0, 0)))
    finish(c, P, "Smokehouse")
    return c, 3.2


@builder("m_oven")
def _m_oven():
    """Bakery oven: a plastered dome on a brick base with a glowing arch, a chimney, a little
    tiled roof on posts, and a table with bread."""
    c = new_coll("m_oven")
    P = [box(c, "base", (1.3, 1.15, 0.5), (0.05, 0.14, 0.25), "Brick", bevel=0.03)]
    P.append(box(c, "slab", (1.4, 1.25, 0.08), (0.05, 0.14, 0.53), "Stone", bevel=0.02))
    P.append(ball(c, "dome", 0.54, (0.05, 0.2, 0.56), "WallPlaster", sub=3, scale=(1.05, 0.95, 0.88)))
    bm_y = -0.36
    for k in range(9):                        # the brick arch round the mouth
        a = math.pi * k / 8
        P.append(box(c, "arch", (0.11, 0.16, 0.1), (0.05 + math.cos(a) * 0.25, bm_y, 0.6 + math.sin(a) * 0.25), "Brick", rot=(0, -a + math.pi / 2, 0), bevel=0.012))
    P.append(cyl(c, "mouth", 0.21, 0.21, 0.1, (0.05, bm_y + 0.0, 0.6), "RoofDark", verts=20, rot=(math.pi / 2, 0, 0)))
    P.append(cyl(c, "glow", 0.15, 0.15, 0.03, (0.05, bm_y - 0.045, 0.64), "Hub", verts=16, rot=(math.pi / 2, 0, 0)))
    P.append(ball(c, "ember", 0.09, (0.05, bm_y - 0.03, 0.62), "Red", scale=(1.4, 0.6, 0.7)))
    P.append(box(c, "sill", (0.6, 0.2, 0.06), (0.05, bm_y - 0.06, 0.55), "Stone", bevel=0.015))
    P.append(box(c, "wood", (0.5, 0.04, 0.3), (0.05, -0.44, 0.24), "RoofDark"))
    for k in range(6):
        P.append(cyl(c, "log", 0.06, 0.06, 0.12, (-0.1 + (k % 3) * 0.14 + (k // 3) * 0.05, -0.46, 0.15 + (k // 3) * 0.12), "Wood", verts=9, rot=(math.pi / 2, 0, 0)))
    P.append(box(c, "ch", (0.26, 0.26, 0.85), (0.05, 0.56, 1.1), "Brick", bevel=0.02))
    P.append(box(c, "chc", (0.34, 0.34, 0.07), (0.05, 0.56, 1.54), "Stone", bevel=0.015))
    empty(c, "ChimneyTop", (0.05, 0.56, 1.66))
    # a bread table on the left with loaves, and a peel leaning on the oven
    P.append(box(c, "tt", (0.3, 0.66, 0.05), (-0.78, -0.1, 0.44), "Wood", bevel=0.012))
    for (tx, ty) in ((-0.89, -0.38), (-0.67, -0.38), (-0.89, 0.18), (-0.67, 0.18)):
        P.append(box(c, "tl", (0.05, 0.05, 0.42), (tx, ty, 0.21), "WoodDark"))
    for k in range(3):
        P.append(ball(c, "loaf", 0.085, (-0.78, -0.32 + k * 0.2, 0.5), "Pot", scale=(1.35, 0.9, 0.75)))
    P.append(cyl(c, "pie", 0.1, 0.085, 0.05, (-0.78, 0.16, 0.5), "Metal", verts=16))
    P.append(ball(c, "piet", 0.092, (-0.78, 0.16, 0.52), "Burlap", scale=(1, 1, 0.4)))
    P.append(rod(c, "peel", (0.72, -0.62, 0.02), (0.62, -0.4, 1.0), 0.018, "Wood"))
    P.append(box(c, "peelb", (0.2, 0.02, 0.24), (0.735, -0.65, 0.12), "Wood", rot=(-0.22, 0.1, 0), bevel=0.008))
    finish(c, P, "Oven")
    return c, 3.0


@builder("m_sawmill")
def _m_sawmill():
    """Sawmill: an open shed over a bench with a round blade, a log on it, stacked planks."""
    c = new_coll("m_sawmill")
    P = []
    for x in (-0.82, 0.82):
        for y, h in ((-0.56, 1.35), (0.62, 1.1)):
            P.append(box(c, "post", (0.09, 0.09, h), (x, y, h / 2), "Wood", bevel=0.012))
    P.append(box(c, "roof", (1.98, 1.52, 0.07), (0, 0.03, 1.28), "RoofBrown", rot=(-0.21, 0, 0), bevel=0.02))
    P.append(box(c, "roofu", (1.9, 1.44, 0.04), (0, 0.03, 1.225), "WoodDark", rot=(-0.21, 0, 0)))
    P.append(box(c, "beam", (1.76, 0.08, 0.1), (0, -0.56, 1.3), "Wood", bevel=0.01))
    P.append(box(c, "back", (1.64, 0.04, 0.5), (0, 0.62, 0.72), "WoodDark"))
    P.append(box(c, "bench", (1.3, 0.5, 0.08), (0.05, -0.05, 0.46), "Wood", bevel=0.015))
    for x in (-0.5, 0.6):
        for y in (-0.24, 0.14):
            P.append(box(c, "bl", (0.07, 0.07, 0.42), (x, y, 0.21), "WoodDark"))
    P.append(cyl(c, "blade", 0.27, 0.27, 0.02, (0.15, -0.12, 0.56), "Chrome", verts=28, rot=(math.pi / 2, 0, 0)))
    for k in range(20):
        a = 2 * math.pi * k / 20
        P.append(box(c, "tooth", (0.045, 0.022, 0.045), (0.15 + math.cos(a) * 0.27, -0.12, 0.56 + math.sin(a) * 0.27), "Chrome", rot=(0, -a + 0.6, 0)))
    P.append(cyl(c, "hub", 0.05, 0.05, 0.05, (0.15, -0.12, 0.56), "Red", verts=14, rot=(math.pi / 2, 0, 0)))
    P.append(cyl(c, "log", 0.115, 0.115, 0.62, (-0.42, -0.12, 0.61), "Bark", verts=14, rot=(0, math.pi / 2, 0)))
    P.append(cyl(c, "loge", 0.095, 0.095, 0.63, (-0.42, -0.12, 0.61), "Wood", verts=14, rot=(0, math.pi / 2, 0)))
    for r in range(3):
        for k in range(3 - (r == 2)):
            P.append(box(c, "plank", (0.95, 0.12, 0.05), (0.2, -0.78 + k * 0.135, 0.03 + r * 0.055), "Wood", rot=(0, 0, 0.02 * (r - 1)), bevel=0.006))
    P.append(ball(c, "dust", 0.17, (0.2, -0.2, 0.0), "Hub", scale=(1.5, 1.1, 0.45)))
    for k, (x, y, z) in enumerate(((-0.72, 0.34, 0.11), (-0.48, 0.34, 0.11), (-0.6, 0.34, 0.31))):
        P.append(cyl(c, "lg", 0.115, 0.115, 0.55, (x, y, z), "Bark", verts=12, rot=(math.pi / 2, 0, 0)))
        P.append(cyl(c, "lge", 0.095, 0.095, 0.56, (x, y, z), "Wood", verts=12, rot=(math.pi / 2, 0, 0)))
    finish(c, P, "Sawmill")
    return c, 3.2


@builder("m_loom")
def _m_loom():
    """Loom: an upright timber frame with a striped cloth on it, a stool and balls of wool."""
    c = new_coll("m_loom")
    P = []
    for sx in (-1, 1):
        P.append(box(c, "up", (0.07, 0.08, 1.0), (sx * 0.36, 0.1, 0.5), "Wood", bevel=0.012))
        P.append(box(c, "foot", (0.08, 0.56, 0.06), (sx * 0.36, 0.0, 0.03), "WoodDark", bevel=0.012))
        P.append(rod(c, "brace", (sx * 0.36, -0.22, 0.05), (sx * 0.36, 0.08, 0.5), 0.025, "WoodDark"))
    for z in (0.98, 0.3):
        P.append(cyl(c, "roll", 0.05, 0.05, 0.84, (0, 0.1, z), "WoodDark", verts=14, rot=(0, math.pi / 2, 0)))
        for sx in (-1, 1):
            P.append(ball(c, "rk", 0.055, (sx * 0.43, 0.1, z), "Brass"))
    cols = ["Trim", "Blue", "Trim", "Red", "Trim", "Hub", "Trim", "Blue"]
    for k, m in enumerate(cols):
        P.append(box(c, "cloth", (0.56, 0.025, 0.05), (0, 0.06, 0.35 + k * 0.05), m))
    for k in range(12):
        P.append(rod(c, "warp", (-0.26 + k * 0.047, 0.06, 0.74), (-0.26 + k * 0.047, 0.06, 0.97), 0.006, "Trim", verts=4))
    P.append(box(c, "beater", (0.7, 0.07, 0.05), (0, 0.04, 0.77), "Wood", bevel=0.01))
    P.append(cyl(c, "stool", 0.13, 0.13, 0.045, (0.02, -0.3, 0.25), "Wood", verts=16, bevel=0.01))
    for k in range(3):
        a = k * 2.094 + 0.5
        P.append(rod(c, "sl", (0.02 + math.cos(a) * 0.13, -0.3 + math.sin(a) * 0.13, 0), (0.02 + math.cos(a) * 0.07, -0.3 + math.sin(a) * 0.07, 0.24), 0.02, "WoodDark"))
    P.append(cyl(c, "bask", 0.13, 0.15, 0.13, (-0.33, -0.34, 0.065), "Burlap", verts=16))
    for (dx, dy, m) in ((-0.05, 0.02, "Trim"), (0.06, -0.03, "Blue"), (0.01, 0.07, "Red")):
        P.append(ball(c, "yarn", 0.07, (-0.33 + dx, -0.34 + dy, 0.15), m))
    finish(c, P, "Loom")
    return c, 2.0


# ---------------------------------------------------------------- build-9e: sheep and horse
# Parts stay separate objects, each with its origin at the joint, so the game can move them
# (game/scripts/animal_rig.gd): Body, Head, Tail, LegFL, LegFR, LegBL, LegBR, Saddle.
def clay(c, name, prims, material, voxel=0.018, smooth=6, faces=900):
    """Balls and limbs melted into one soft shape. prims: ("b", centre, radius, scale) or
    ("r", a, b, r1, r2)."""
    obs = []
    for q in prims:
        if q[0] == "b":
            obs.append(ball(c, "p", q[2], q[1], material, sub=3, scale=q[3] if len(q) > 3 else (1, 1, 1)))
        else:
            a, b = Vector(q[1]), Vector(q[2])
            n = max(2, int((b - a).length / (min(q[3], q[4]) * 0.45)))
            for i in range(n + 1):
                t = i / n
                obs.append(ball(c, "p", q[3] + (q[4] - q[3]) * t, a.lerp(b, t), material, sub=2))
    ob = join(c, obs, name)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    m = ob.modifiers.new("r", "REMESH"); m.mode = "VOXEL"; m.voxel_size = voxel; m.use_smooth_shade = True
    s = ob.modifiers.new("s", "SMOOTH"); s.iterations = smooth; s.factor = 0.5
    apply_mods(ob)
    k = len(ob.data.polygons)
    if k > faces:
        d = ob.modifiers.new("d", "DECIMATE"); d.ratio = faces / k
        apply_mods(ob)
    for p in ob.data.polygons:
        p.use_smooth = True
    return ob


def part(c, obs, name, pivot):
    """Join obs into one named part whose origin is the joint."""
    ob = join(c, obs, name)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    ob.data.transform(Matrix.Translation(-Vector(pivot)))
    ob.location = pivot
    return ob


@builder("horse")
def _horse():
    c = new_coll("horse")
    body = clay(c, "b", [("b", (0, 0.3, 0.7), 0.225, (0.95, 1.05, 1.0)), ("b", (0, 0.02, 0.69), 0.205, (0.98, 1.3, 0.98)),
                         ("b", (0, -0.27, 0.72), 0.215, (0.92, 1.0, 1.02)), ("b", (0, -0.42, 0.78), 0.13),
                         ("b", (0.09, 0.36, 0.62), 0.14), ("b", (-0.09, 0.36, 0.62), 0.14),
                         ("b", (0.09, -0.3, 0.62), 0.12), ("b", (-0.09, -0.3, 0.62), 0.12)], "Coat", 0.02, 8, 900)
    part(c, [body], "Body", (0, 0, 0))
    # head and neck, turning where the neck meets the shoulders
    nk = (0, -0.36, 0.8)
    H = [clay(c, "h", [("r", (0, -0.33, 0.78), (0, -0.53, 1.16), 0.15, 0.1), ("b", (0, -0.57, 1.2), 0.125, (0.92, 1.05, 1.0)),
                       ("r", (0, -0.6, 1.19), (0, -0.78, 1.06), 0.105, 0.085)], "Coat", 0.016, 6, 800)]
    H.append(ball(c, "muz", 0.095, (0, -0.815, 1.035), "Muzzle", sub=2, scale=(0.92, 0.95, 0.88)))
    bz = ball(c, "blaze", 0.1, (0, -0.655, 1.165), "CoatLight", sub=2, scale=(0.32, 1.5, 0.5))
    bz.rotation_euler = (0.62, 0, 0)
    bz.location = (0, -0.7, 1.175)
    H.append(bz)
    for s in (-1, 1):
        H.append(ball(c, "nos", 0.016, (s * 0.045, -0.893, 1.06), "Hoof", sub=1))
        H.append(ball(c, "eye", 0.026, (s * 0.103, -0.625, 1.215), "Eye", sub=2, scale=(0.6, 1, 1.25)))
        H.append(ball(c, "gl", 0.008, (s * 0.118, -0.635, 1.228), "CoatLight", sub=1))
        e = cyl(c, "ear", 0.042, 0.008, 0.13, (s * 0.062, -0.525, 1.36), "Coat", verts=8, rot=(-0.12, s * 0.22, 0))
        e.scale = (1, 0.6, 1)
        H.append(e)
        e2 = cyl(c, "earin", 0.024, 0.004, 0.09, (s * 0.062, -0.545, 1.35), "Muzzle", verts=6, rot=(-0.12, s * 0.22, 0))
        e2.scale = (1, 0.5, 1)
        H.append(e2)
    mane = []
    for k in range(8):                       # the mane, falling to one side
        t = k / 7.0
        y, z = -0.27 - 0.23 * t, 0.98 + 0.33 * t
        mane.append(("b", (0.0, y, z), 0.052, (0.8, 1.1, 1.0)))
        mane.append(("b", (0.075, y - 0.01, z - 0.07), 0.052, (0.7, 1.05, 1.3)))
        if k < 6:
            mane.append(("b", (0.115, y - 0.02, z - 0.16), 0.042, (0.65, 1.0, 1.3)))
    mane += [("b", (0, -0.57, 1.335), 0.055), ("b", (0.01, -0.635, 1.3), 0.045, (0.9, 1, 1.2)), ("b", (0.02, -0.675, 1.255), 0.032, (0.9, 0.9, 1.4))]
    H.append(clay(c, "mane", mane, "Mane", 0.014, 2, 700))
    part(c, H, "Head", nk)
    part(c, [clay(c, "t", [("r", (0, 0.5, 0.86), (0, 0.6, 0.78), 0.05, 0.065), ("r", (0, 0.6, 0.78), (0, 0.63, 0.5), 0.068, 0.075),
                           ("r", (0, 0.63, 0.5), (0, 0.6, 0.32), 0.07, 0.02)], "Mane", 0.016, 3, 260)], "Tail", (0, 0.5, 0.84))
    for nm, x, y in (("LegFL", 0.115, -0.3), ("LegFR", -0.115, -0.3), ("LegBL", 0.115, 0.34), ("LegBR", -0.115, 0.34)):
        back = y > 0
        kn = (x, y + (0.05 if back else -0.01), 0.33)
        L = [clay(c, "l", [("r", (x, y, 0.62), kn, 0.1 if back else 0.085, 0.055), ("r", kn, (x, y, 0.13), 0.05, 0.046)], "Coat", 0.014, 4, 260)]
        L.append(cyl(c, "sock", 0.062, 0.05, 0.13, (x, y, 0.125), "CoatLight", verts=12, bevel=0.012))
        L.append(cyl(c, "hoof", 0.072, 0.056, 0.075, (x, y - 0.006, 0.038), "Hoof", verts=12, bevel=0.01))
        part(c, L, nm, (x, y, 0.6))
    # the saddle, shown while you ride
    S = []
    bl = clay(c, "bk", [("b", (0, 0.03, 0.715), 0.215, (1.04, 0.95, 1.0))], "Blanket", 0.018, 2, 500)
    bm = bmesh.new(); bm.from_mesh(bl.data)
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.z < 0.66], context="VERTS"); bm.to_mesh(bl.data); bm.free()
    S.append(bl)
    for s in (-1, 1):
        S.append(rod(c, "strap", (s * 0.2, 0.0, 0.78), (s * 0.225, 0.0, 0.5), 0.014, "Leather"))
        S.append(cyl(c, "stir", 0.045, 0.045, 0.02, (s * 0.232, 0.0, 0.47), "Brass", verts=12, rot=(0, math.pi / 2, 0)))
    S.append(clay(c, "seat", [("b", (0, 0.02, 0.905), 0.12, (1.0, 1.15, 0.42)), ("b", (0, 0.15, 0.94), 0.085, (1.2, 0.5, 0.8)), ("b", (0, -0.1, 0.945), 0.045, (0.9, 0.9, 1.3))], "Leather", 0.014, 3, 420))
    part(c, S, "Saddle", (0, 0, 0))
    return c, 2.2


@builder("sheep")
def _sheep():
    c = new_coll("sheep")
    rnd = random.Random(5)
    prims = [("b", (0, 0.02, 0.42), 0.24, (1.0, 1.3, 0.95))]
    for k in range(46):                      # curls all over a barrel
        a = k * 2.39996
        u = 1 - 2 * (k + 0.5) / 46
        r = math.sqrt(1 - u * u)
        p = Vector((math.cos(a) * r * 0.225, 0.02 + u * 0.3, 0.42 + math.sin(a) * r * 0.21))
        prims.append(("b", p, 0.068 + rnd.random() * 0.018))
    body = clay(c, "b", prims, "Wool", 0.017, 1, 1700)
    part(c, [body], "Body", (0, 0, 0))
    nk = (0, -0.28, 0.5)
    H = [clay(c, "f", [("b", (0, -0.4, 0.57), 0.1, (0.92, 1.0, 1.05)), ("r", (0, -0.42, 0.56), (0, -0.51, 0.49), 0.085, 0.066), ("r", (0, -0.28, 0.5), (0, -0.38, 0.56), 0.09, 0.085)], "Face", 0.014, 5, 520)]
    H.append(ball(c, "mz", 0.052, (0, -0.548, 0.475), "Muzzle", sub=2, scale=(1.05, 0.7, 0.8)))
    for s in (-1, 1):
        H.append(ball(c, "nos", 0.009, (s * 0.018, -0.582, 0.487), "Hoof", sub=1))
        H.append(ball(c, "eye", 0.026, (s * 0.068, -0.47, 0.6), "Eye", sub=2, scale=(0.8, 0.8, 1)))
        H.append(ball(c, "pup", 0.0155, (s * 0.075, -0.489, 0.6), "Pupil", sub=2, scale=(0.8, 0.8, 1.15)))
        e = ball(c, "ear", 0.05, (s * 0.135, -0.385, 0.6), "Face", sub=2, scale=(1.35, 0.5, 0.68))
        e.rotation_euler = (0, s * 0.42, s * 0.2)
        H.append(e)
    top = [("b", (0, -0.36, 0.665), 0.075)]
    for k in range(7):
        a = k * 2 * math.pi / 7
        top.append(("b", (math.cos(a) * 0.055, -0.37 + math.sin(a) * 0.06, 0.66), 0.044))
    H.append(clay(c, "top", top, "Wool", 0.014, 1, 300))
    ruff = []
    for k in range(9):
        a = k * 2 * math.pi / 9
        ruff.append(("b", (math.cos(a) * 0.1, -0.29, 0.5 + math.sin(a) * 0.1), 0.066))
    H.append(clay(c, "ruff", ruff + [("b", (0, -0.27, 0.5), 0.12)], "Wool", 0.017, 1, 420))
    part(c, H, "Head", nk)
    part(c, [clay(c, "t", [("b", (0, 0.35, 0.46), 0.05), ("b", (0, 0.385, 0.42), 0.05, (0.9, 0.9, 1.1)), ("b", (0, 0.39, 0.375), 0.036)], "Wool", 0.014, 1, 160)], "Tail", (0, 0.33, 0.46))
    for nm, x, y in (("LegFL", 0.115, -0.17), ("LegFR", -0.115, -0.17), ("LegBL", 0.115, 0.2), ("LegBR", -0.115, 0.2)):
        L = [cyl(c, "l", 0.034, 0.042, 0.24, (x, y, 0.17), "Face", verts=10)]
        L.append(cyl(c, "h", 0.046, 0.036, 0.055, (x, y - 0.004, 0.028), "Hoof", verts=10, bevel=0.008))
        L.append(ball(c, "wl", 0.066, (x, y, 0.27), "Wool", sub=2, scale=(1, 1, 0.8)))
        part(c, L, nm, (x, y, 0.3))
    return c, 1.6


# ---------------------------------------------------------------- build-9f: weather clothes
# Made to a unit size; chibi.gd scales them to the farmer. Coats: 1 wide, 1 tall, standing on 0.
# Hats: head radius 1, sitting at 0. The scarf: neck radius 1.
def lathe(c, name, profile, material, segs=28, wave=0, amp=0.0, shape=None):
    """Spin (radius, height) points round Z. wave/amp: ribs. shape(angle, i, r, z) -> (r, z)."""
    bm = bmesh.new()
    rows = []
    for i, (r, z) in enumerate(profile):
        row = []
        for k in range(segs):
            a = 2 * math.pi * k / segs
            rr, zz = r * (1 + amp * math.cos(wave * a)), z
            if shape:
                rr, zz = shape(a, i, rr, zz)
            row.append(bm.verts.new((math.cos(a) * rr, math.sin(a) * rr, zz)))
        rows.append(row)
    for i in range(len(rows) - 1):
        for k in range(segs):
            j = (k + 1) % segs
            bm.faces.new((rows[i][k], rows[i][j], rows[i + 1][j], rows[i + 1][k]))
    for row in (rows[0], rows[-1]):
        if (row[0].co - row[segs // 2].co).length > 1e-4:
            bm.faces.new(row)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return mesh_obj(name, bm, c, material, smooth=True)


@builder("wear_rain_coat")
def _wear_rain_coat():
    c = new_coll("wear_rain_coat")
    fold = lambda a, i, r, z: (r * (1 + 0.03 * math.cos(7 * a) * max(0.0, 1 - z * 1.8)), z)
    P = [lathe(c, "coat", [(0.5, 0.0), (0.575, 0.0), (0.585, 0.035), (0.56, 0.06), (0.53, 0.3), (0.495, 0.55), (0.455, 0.78), (0.39, 0.92), (0.27, 0.99)], "WearA", 42, shape=fold)]
    P.append(lathe(c, "yoke", [(0.505, 0.6), (0.515, 0.6), (0.478, 0.79), (0.41, 0.93), (0.3, 1.0)], "WearB", 32))
    P.append(lathe(c, "collar", [(0.3, 0.93), (0.4, 0.93), (0.415, 1.03), (0.37, 1.07), (0.32, 1.03)], "WearA", 28))
    P.append(box(c, "placket", (0.13, 0.03, 0.88), (0, -0.505, 0.45), "WearB", rot=(-0.15, 0, 0), bevel=0.01))
    for k, (y, z) in enumerate(((-0.585, 0.17), (-0.555, 0.4), (-0.52, 0.63))):
        P.append(cyl(c, "btn", 0.035, 0.035, 0.03, (0, y, z), "WearC", verts=12, rot=(math.pi / 2, 0, 0)))
    for s in (-1, 1):
        a = s * 0.62
        P.append(box(c, "pocket", (0.2, 0.05, 0.17), (math.sin(a) * 0.55, -math.cos(a) * 0.55, 0.26), "WearB", rot=(-0.1, 0, a), bevel=0.02))
        P.append(box(c, "flap", (0.22, 0.06, 0.06), (math.sin(a) * 0.553, -math.cos(a) * 0.553, 0.35), "WearA", rot=(-0.1, 0, a), bevel=0.015))
    finish(c, P, "RainCoat")
    return c, 1.9


@builder("wear_rain_hat")
def _wear_rain_hat():
    c = new_coll("wear_rain_hat")
    P = [lathe(c, "crown", [(1.0, -0.02), (0.97, 0.2), (0.86, 0.42), (0.64, 0.58), (0.36, 0.67), (0.0, 0.7)], "WearA", 32, wave=8, amp=0.012)]
    def brim(a, i, r, z):                    # short and turned up in front, long and low behind
        back = 0.5 + 0.5 * math.sin(a)       # 1 at the back (+Y), 0 in front
        k = (r - 0.97) / 0.5
        side = abs(math.cos(a))
        return 0.97 + k * (0.3 + 0.52 * back), z + k * (0.1 * (1 - back) - 0.42 * back - 0.08 * side)
    P.append(lathe(c, "brim", [(0.97, 0.03), (1.2, 0.02), (1.47, 0.0), (1.47, -0.06), (1.2, -0.05), (0.97, -0.05)], "WearA", 40, shape=brim))
    P.append(lathe(c, "band", [(1.0, 0.02), (1.035, 0.02), (1.025, 0.13), (0.985, 0.13)], "WearB", 32))
    P.append(ball(c, "top", 0.07, (0, 0, 0.71), "WearB", sub=2, scale=(1, 1, 0.5)))
    finish(c, P, "RainHat")
    return c, 4.2


@builder("wear_cold_coat")
def _wear_cold_coat():
    c = new_coll("wear_cold_coat")
    P = [lathe(c, "body", [(0.47, 0.08), (0.555, 0.1), (0.57, 0.2), (0.545, 0.45), (0.49, 0.72), (0.41, 0.9), (0.28, 0.98)], "WearA", 32)]
    P.append(lathe(c, "hem", [(0.46, 0.0), (0.535, 0.0), (0.545, 0.07), (0.535, 0.13), (0.46, 0.13)], "WearB", 72, wave=24, amp=0.018))
    P.append(lathe(c, "neck", [(0.27, 0.9), (0.385, 0.9), (0.395, 0.98), (0.375, 1.06), (0.27, 1.06)], "WearB", 60, wave=20, amp=0.02))
    P.append(lathe(c, "band", [(0.545, 0.46), (0.552, 0.46), (0.518, 0.66), (0.51, 0.66)], "WearC", 32))
    for k in range(18):                      # a row of little diamonds, and dots above and below
        a = 2 * math.pi * k / 18
        P.append(box(c, "dia", (0.075, 0.02, 0.075), (math.cos(a) * 0.54, math.sin(a) * 0.54, 0.56), "WearA" if k % 2 else "WearB", rot=(0, math.pi / 4, a + math.pi / 2)))
        for z, r in ((0.38, 0.558), (0.73, 0.492)):
            P.append(box(c, "dot", (0.035, 0.02, 0.035), (math.cos(a + 0.17) * r, math.sin(a + 0.17) * r, z), "WearC", rot=(0, 0, a + 0.17 + math.pi / 2)))
    finish(c, P, "Sweater")
    return c, 1.9


@builder("wear_cold_hat")
def _wear_cold_hat():
    c = new_coll("wear_cold_hat")
    P = [lathe(c, "cap", [(1.0, 0.05), (1.0, 0.25), (0.9, 0.5), (0.68, 0.7), (0.38, 0.82), (0.0, 0.86)], "WearA", 80, wave=20, amp=0.02)]
    P.append(lathe(c, "cuff", [(0.98, -0.1), (1.09, -0.1), (1.12, 0.05), (1.09, 0.22), (0.98, 0.22)], "WearC", 88, wave=22, amp=0.022))
    P.append(lathe(c, "stripe", [(0.99, 0.34), (1.0, 0.34), (0.935, 0.47), (0.92, 0.47)], "WearB", 80, wave=20, amp=0.02))
    prims = [("b", (0, 0, 1.02), 0.2)]
    for k in range(26):
        a = k * 2.39996
        u = 1 - 2 * (k + 0.5) / 26
        r = math.sqrt(1 - u * u)
        prims.append(("b", (math.cos(a) * r * 0.2, math.sin(a) * r * 0.2, 1.02 + u * 0.2), 0.075))
    P.append(clay(c, "bob", prims, "WearC", 0.035, 1, 500))
    finish(c, P, "KnitHat")
    return c, 3.6


@builder("wear_scarf")
def _wear_scarf():
    c = new_coll("wear_scarf")
    prims = []
    for k in range(30):
        a = 2 * math.pi * k / 30
        prims.append(("b", (math.cos(a) * 0.86, math.sin(a) * 0.86, 0.05 * math.sin(3 * a)), 0.27, (1, 1, 0.95)))
        prims.append(("b", (math.cos(a) * 0.8, math.sin(a) * 0.8, 0.27 + 0.05 * math.cos(2 * a)), 0.23))
    P = [clay(c, "ring", prims, "WearC", 0.05, 3, 900)]
    P.append(ball(c, "knot", 0.26, (0.34, -1.02, 0.03), "WearC", sub=2, scale=(1, 0.8, 1)))
    for x, y, L, rz in ((0.28, -1.13, 1.25, -0.08), (0.56, -1.02, 0.95, 0.16)):
        P.append(box(c, "tail", (0.34, 0.12, L), (x, y, -L / 2 - 0.05), "WearC", rot=(0.06, rz, 0), bevel=0.04))
        for q in (0.62, 0.78):
            P.append(box(c, "st", (0.35, 0.13, 0.09), (x - math.sin(rz) * L * (q - 0.5) , y, -L * q - 0.05), "WearA", rot=(0.06, rz, 0), bevel=0.02))
        for k in range(5):
            P.append(box(c, "fr", (0.035, 0.05, 0.14), (x - 0.13 + k * 0.065 - math.sin(rz) * L * 0.52, y - 0.0, -L - 0.1), "WearC", rot=(0, rz, 0)))
    finish(c, P, "Scarf")
    return c, 4.4


def export(coll, name):
    os.makedirs(OUT, exist_ok=True)
    for o in bpy.context.view_layer.objects:
        o.select_set(False)
    for o in coll.all_objects:
        o.select_set(True)
    path = os.path.join(OUT, name + ".glb")
    bpy.ops.export_scene.gltf(filepath=path, use_selection=True, export_format="GLB",
                              export_apply=True, export_yup=True, export_materials="EXPORT",
                              export_cameras=False, export_lights=False)
    return path


def preview(coll, name, size=3.0, focus=(0, 0, 1.0), ground=0.0):
    os.makedirs(PREV, exist_ok=True)
    sc = bpy.context.scene
    for c in bpy.data.collections:
        lc = sc.view_layers[0].layer_collection.children.get(c.name)
        if lc:
            lc.exclude = c != coll and c.name != "_stage"
    cam = bpy.data.objects.get("_cam")
    if cam is None:
        stage = new_coll("_stage")
        cd = bpy.data.cameras.new("_cam")
        cd.type = "ORTHO"
        cam = bpy.data.objects.new("_cam", cd)
        stage.objects.link(cam)
        ld = bpy.data.lights.new("_sun", "SUN")
        ld.energy = 3.5
        sun = bpy.data.objects.new("_sun", ld)
        sun.rotation_euler = (math.radians(50), 0, math.radians(35))
        stage.objects.link(sun)
        bm = bmesh.new()
        bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=6)
        g = mesh_obj("_ground", bm, stage, "Stone")
        sc.camera = cam
        sc.render.resolution_x = 900
        sc.render.resolution_y = 900
        w = sc.world or bpy.data.worlds.new("w")
        sc.world = w
        w.use_nodes = True
        bg = w.node_tree.nodes.get("Background")
        if bg:
            bg.inputs[0].default_value = (0.9, 0.88, 0.82, 1)
            bg.inputs[1].default_value = 0.9
    bpy.data.objects["_ground"].location.z = ground
    cam.data.ortho_scale = size
    d = Vector((1, -1, 0.95)).normalized()  # like the game: looking down at about 35 degrees
    f = Vector(focus)
    cam.location = f + d * 20
    cam.rotation_euler = (d * -1).to_track_quat("-Z", "Y").to_euler()
    sc.render.filepath = os.path.join(PREV, name + ".png")
    bpy.ops.render.render(write_still=True)


@builder("tree_round_a")
def _t1():
    return tree_round("tree_round_a", 1, 1.0, 1.0), 3.2


@builder("tree_round_b")
def _t2():
    return tree_round("tree_round_b", 4, 0.9, 1.15, puffs=9, size=0.33), 3.2


@builder("tree_poplar")
def _t3():
    return tree_poplar("tree_poplar", 7), 3.6


@builder("tree_pine")
def _t4():
    return tree_pine("tree_pine", 3), 3.2


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    names = [a for a in argv if not a.startswith("--")] or list(BUILDERS)
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_EEVEE"
    for o in list(sc.collection.objects):
        bpy.data.objects.remove(o, do_unlink=True)
    done = []
    for n in names:
        r = BUILDERS[n]()
        coll, size = r if isinstance(r, tuple) else (r, SIZES.get(n, 4.2))
        export(coll, n)
        if "--preview" in argv:
            if n.startswith("tool_"):
                preview(coll, n, size, (0, 0, 0.12), ground=-0.5)
            else:
                preview(coll, n, size, (0, 0, size * 0.32))
        tris = sum(len(o.data.polygons) for o in coll.all_objects if o.type == "MESH")
        done.append("%s faces=%d" % (n, tris))
    if "--save" in argv:
        bpy.ops.wm.save_as_mainfile(filepath=os.path.join(ROOT, "blender", "pocket_acres_art.blend"))
    print("MAKE_ART_DONE", "; ".join(done))


main()
