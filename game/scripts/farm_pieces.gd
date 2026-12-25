class_name FarmPieces
## Models for the blank-canvas farm, built in code from the same textured materials as the
## hand-built farm (FarmLook), so roofs get snow in winter and leaves turn in autumn.

const ROCK_MODELS := ["res://assets/nature/rock_largeA.glb", "res://assets/nature/rock_largeB.glb",
	"res://assets/nature/rock_tallA.glb", "res://assets/nature/rock_smallA.glb"]

static var _mats := {}


static func _look(name: String) -> Material:
	FarmLook._build_table()
	return FarmLook._table.get(name)


static func mat(hex: String, rough := 0.85, res_name := "") -> StandardMaterial3D:
	var key := hex + res_name
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(hex)
		m.roughness = rough
		if res_name != "":
			m.resource_name = res_name
		_mats[key] = m
	return _mats[key]


## Repaint a model: every surface whose colour is wall_hex (or, for wall_hex "siding", the
## cabin's textured siding) gets the new colour.
static func apply_paint(root: Node, wall_hex: String, new_hex: String) -> void:
	if new_hex == "":
		return
	var target := Color(wall_hex) if wall_hex != "siding" else Color.WHITE
	var painted := mat(new_hex, 0.85)
	for n in root.find_children("*", "", true, false):
		if n is MeshInstance3D and (n as MeshInstance3D).mesh:
			# Our own models: walls are surface overrides tagged "paint".
			var mi := n as MeshInstance3D
			for si in mi.mesh.get_surface_count():
				var so := mi.get_surface_override_material(si) as StandardMaterial3D
				if so and so.has_meta("paint"):
					var t := so.duplicate() as StandardMaterial3D
					t.albedo_color = Color(new_hex).darkened(1.0 - float(so.get_meta("paint")))
					mi.set_surface_override_material(si, t)
		var m: Material = null
		if n is MeshInstance3D:
			m = n.material_override
		elif n is CSGShape3D:
			m = n.material
		if not (m is StandardMaterial3D):
			continue
		var sm := m as StandardMaterial3D
		if sm.has_meta("paint"):
			# A Quaternius building's walls: keep the planks, tint them (darker parts stay darker).
			var t := sm.duplicate() as StandardMaterial3D
			t.albedo_color = Color(new_hex).darkened(1.0 - float(sm.get_meta("paint")))
			n.material_override = t
			continue
		var hit := false
		if wall_hex == "siding":
			hit = sm.albedo_texture != null and sm.resource_name.contains("Siding")
		else:
			hit = sm.albedo_color.is_equal_approx(target)
		if not hit:
			continue
		var use: Material = painted
		if wall_hex == "siding": # keep the boards' texture, tinted
			var t := sm.duplicate() as StandardMaterial3D
			t.albedo_color = Color(new_hex).lightened(0.15)
			use = t
		if n is MeshInstance3D:
			n.material_override = use
		else:
			n.material = use


# ---------- Quaternius farm buildings (CC0), retextured ----------
## The models come with one flat colour per part (named LightRed, DarkRed, White, RoofBlack,
## Brown, Grey...). Each part gets one of our own tileable textures (planks, shingles,
## plaster; made by tools/make_textures.py), tinted, mapped by position (triplanar), so no
## UVs are needed. Walls keep a "paint" tag so Build mode's paint can recolour them.
const Q_DIR := "res://assets/buildings/"
static var _q_mats := {}


static func _q_tex(name: String) -> Texture2D:
	var path := "res://assets/textures/%s.png" % name
	return load(path) if ResourceLoader.exists(path) else null


static func q_material(part: String, wall_hex: String) -> StandardMaterial3D:
	var base := part.get_slice(".", 0)
	var key := base + wall_hex
	if _q_mats.has(key):
		return _q_mats[key]
	var tex := "planks"
	var col := Color("9a6a42")
	var paint := -1.0
	match base:
		"LightRed":
			col = Color(wall_hex)
			paint = 1.0
		"DarkRed":
			col = Color(wall_hex).darkened(0.22)
			paint = 0.78
		"White":
			col = Color("f2ebdd")
			tex = "plaster"
		"RoofBlack":
			col = Color("5d5650")
			tex = "shingles"
		"Brown", "LightBrown":
			col = Color("a8774b")
		"DarkBrown":
			col = Color("7a5232")
		"Grey":
			col = Color("a7a39b")
			tex = "plaster"
		"DarkGrey":
			col = Color("77736c")
			tex = "plaster"
		"Black":
			col = Color("3d3936")
			tex = "plaster"
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.albedo_texture = _q_tex(tex)
	m.uv1_triplanar = true
	m.uv1_triplanar_sharpness = 4.0
	m.uv1_scale = Vector3.ONE * (0.45 if tex == "shingles" else 0.36)
	m.roughness = 0.88
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.resource_name = "Q_" + base
	if base == "RoofBlack":
		_add_roof(m)
	if paint > 0.0:
		m.set_meta("paint", paint)
	_q_mats[key] = m
	return m


## Load a Quaternius building, scaled; parts named "Blades" turn (see the "spin" group).
## Returns null if the model isn't there (the hand-made one is used instead).
static func q_model(file: String, s: float, wall_hex: String = "b8473a") -> Node3D:
	var path := Q_DIR + file
	if not ResourceLoader.exists(path):
		return null
	var m := (load(path) as PackedScene).instantiate() as Node3D
	m.scale = Vector3.ONE * s
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		var m3 := mi as MeshInstance3D
		if m3.mesh == null or m3.mesh.get_surface_count() == 0:
			continue
		var src := m3.mesh.surface_get_material(0)
		m3.material_override = q_material(src.resource_name if src else "Brown", wall_hex)
		if m3.name.begins_with("Blades"):
			# Spin round the middle of the sails.
			var c := m3.mesh.get_aabb().get_center()
			var pivot := Node3D.new()
			pivot.name = "BladesPivot"
			pivot.transform = Transform3D(m3.transform.basis, m3.transform * c)
			var par := m3.get_parent()
			par.add_child(pivot)
			m3.owner = null
			par.remove_child(m3)
			pivot.add_child(m3)
			m3.transform = Transform3D(Basis(), -c)
			pivot.add_to_group("spin")
	return m


# ---------- our own models (made by tools/make_art.py in Blender) ----------
## Each surface is named after what it is (Wall, Roof, Trim, Glass, leafsGreen...) and gets one
## of our materials here: tileable textures mapped by position like the Quaternius buildings,
## shared flat colours for the small bits. Walls keep a "paint" tag (Build mode's paint);
## roofs are listed so winter can snow on them; glass is the shared window material, which
## lights up at dusk; leaves use the leaf materials the seasons recolour.
const ART_DIR := "res://assets/art/"
## part -> [texture ("" = flat colour), colour, roughness]. "wall" = the colour passed in.
const ART_PARTS := {
	"Wall": ["planks", "wall", 0.88], "WallPlaster": ["plaster", "wall", 0.9],
	"Trim": ["plaster", "f6f0e4", 0.85], "Stone": ["plaster", "a39d94", 0.95],
	"Roof": ["shingles", "6a5f57", 0.88], "RoofBrown": ["shingles", "7a5443", 0.88],
	"RoofRed": ["shingles", "b04f3e", 0.88], "RoofDark": ["plaster", "4f4741", 0.9],
	"Brick": ["planks", "a8553e", 0.9], "Wood": ["planks", "b58a5e", 0.88],
	"WoodDark": ["planks", "7a5232", 0.88], "Door": ["planks", "b8432f", 0.8],
	"DoorDark": ["planks", "6b3a2e", 0.8], "Blue": ["planks", "3f6f8f", 0.8],
	"Green": ["", "6f9a78", 0.6], "Red": ["", "c8423a", 0.5], "Metal": ["", "8a8f96", 0.45],
	"Rubber": ["", "33302d", 0.85], "Hub": ["", "f2c94c", 0.5], "Seat": ["", "3a3a3a", 0.7],
	"Brass": ["", "e3c26a", 0.3], "Light": ["", "fff3c4", 0.2], "Pot": ["", "b8643c", 0.85],
	"Flower": ["", "e86a8a", 0.7], "Bark": ["", "7a4e2e", 0.9], "Burlap": ["", "c9a66b", 0.95],
	"TruckBody": ["", "86aecb", 0.5], "Chrome": ["", "d9dcdf", 0.25], "Cream": ["", "f3e6c8", 0.6],
	"TailLight": ["", "d8453a", 0.4],
}
static var _art_mats := {}
## Roof materials (ours and the Quaternius ones) with their summer colour, for snow.
static var roof_mats: Array[StandardMaterial3D] = []


static func art_material(part: String, wall_hex: String) -> Material:
	var base := part.get_slice(".", 0).get_slice("_", 0)
	match base:
		"Glass": return mat("9fd3e8", 0.15)
		"leafsGreen": return mat("5fae3d", 0.9, "leafsGreen")
		"leafsDark": return mat("3f8a35", 0.9, "leafsDark")
	var spec: Array = ART_PARTS.get(base, ["", "cccccc", 0.85])
	var col: String = wall_hex if spec[1] == "wall" and wall_hex != "" else ("d9b98c" if spec[1] == "wall" else spec[1])
	var key := base + col
	if _art_mats.has(key):
		return _art_mats[key]
	var m: StandardMaterial3D
	if spec[0] == "":
		m = StandardMaterial3D.new()
		m.albedo_color = Color(col)
		m.roughness = spec[2]
	else:
		m = StandardMaterial3D.new()
		m.albedo_color = Color(col)
		m.albedo_texture = _q_tex(spec[0])
		m.uv1_triplanar = true
		m.uv1_triplanar_sharpness = 4.0
		m.uv1_scale = Vector3.ONE * (0.45 if spec[0] == "shingles" else 0.36)
		m.roughness = spec[2]
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.resource_name = "ART_" + base
	if spec[1] == "wall":
		m.set_meta("paint", 1.0)
	if base.begins_with("Roof") and base != "RoofDark":
		_add_roof(m)
	_art_mats[key] = m
	return m


static var _snow := 0.0


static func _add_roof(m: StandardMaterial3D) -> void:
	if not m in roof_mats:
		m.set_meta("summer", m.albedo_color)
		m.albedo_color = m.albedo_color.lerp(Color("f1f4f7"), _snow)
		roof_mats.append(m)


## Winter: 0 = no snow, 1 = white roofs.
static func snow_roofs(amount: float) -> void:
	_snow = amount
	for m in roof_mats:
		if is_instance_valid(m):
			var c: Color = m.get_meta("summer")
			m.albedo_color = c.lerp(Color("f1f4f7"), amount)


## Load one of our models; null if it isn't there (the code-built stand-in is used instead).
static func art_model(file: String, wall_hex := "") -> Node3D:
	var path := ART_DIR + file + ".glb"
	if not ResourceLoader.exists(path):
		return null
	var m := (load(path) as PackedScene).instantiate() as Node3D
	for n in m.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		for si in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(si)
			mi.set_surface_override_material(si, art_material(src.resource_name if src else "", wall_hex))
	# Chimney tops (empties in Blender) become the markers the smoke comes out of.
	for n in m.find_children("ChimneyTop*", "Node3D", true, false):
		if not n is Marker3D:
			chimney_marker(n, Vector3.ZERO)
	return m


static func _box(parent: Node3D, size: Vector3, pos: Vector3, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.material_override = m
	mi.position = pos
	parent.add_child(mi)
	return mi


static func _body(parent: Node3D, size: Vector3, pos: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.position = pos
	body.add_child(cs)
	parent.add_child(body)
	return body


# ---------- buildings ----------
## A small starter cabin, 3 x 3 build tiles. Its front door faces local +Z.
static func cabin() -> Node3D:
	var root := Node3D.new()
	root.name = "Cabin"
	var art := art_model("house_cabin", "c99d6a")
	if art:
		root.add_child(art)
		_body(root, Vector3(2.5, 1.8, 2.1), Vector3(0, 0.9, 0))
		_yard(root)
		return root
	var siding: Material = _look("M_Siding")
	var shingle: Material = _look("M_Shingle")
	var trim := mat("f4ecdc")
	var stone := mat("9c958c", 0.95)
	_box(root, Vector3(2.5, 0.18, 2.1), Vector3(0, 0.09, 0), stone)
	_box(root, Vector3(2.3, 1.25, 1.9), Vector3(0, 0.8, 0), siding if siding else mat("e3d2b0"))
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			_box(root, Vector3(0.1, 1.3, 0.1), Vector3(sx * 1.15, 0.82, sz * 0.95), trim)
	# Gable roof: a prism with an overhang, ridge along X.
	var roof := MeshInstance3D.new()
	var pm := PrismMesh.new()
	pm.size = Vector3(2.3, 0.95, 2.5)
	roof.mesh = pm
	roof.material_override = shingle if shingle else mat("4f4844")
	roof.rotation.y = PI / 2.0
	roof.position = Vector3(0, 1.9, 0)
	root.add_child(roof)
	var gable := MeshInstance3D.new()
	var gm := PrismMesh.new()
	gm.size = Vector3(1.86, 0.8, 2.28)
	gable.mesh = gm
	gable.material_override = siding if siding else mat("e3d2b0")
	gable.rotation.y = PI / 2.0
	gable.position = Vector3(0, 1.82, 0)
	root.add_child(gable)
	# Door, step, windows, chimney.
	_box(root, Vector3(0.5, 0.82, 0.06), Vector3(0, 0.6, 0.97), mat("b8432f"))
	_box(root, Vector3(0.62, 0.06, 0.08), Vector3(0, 1.04, 0.98), trim)
	_box(root, Vector3(0.8, 0.12, 0.45), Vector3(0, 0.06, 1.25), mat("b58a5e"))
	for sx in [-1, 1]:
		_box(root, Vector3(0.46, 0.42, 0.05), Vector3(sx * 0.68, 0.85, 0.97), trim)
		_box(root, Vector3(0.36, 0.32, 0.06), Vector3(sx * 0.68, 0.85, 0.98), mat("9fd3e8", 0.15))
	_box(root, Vector3(0.36, 0.42, 0.05), Vector3(1.17, 0.85, 0.2), trim).rotation.y = PI / 2.0
	_box(root, Vector3(0.3, 0.9, 0.3), Vector3(-0.75, 2.05, -0.35), mat("a0503a"))
	chimney_marker(root, Vector3(-0.75, 2.52, -0.35))
	_body(root, Vector3(2.5, 1.8, 2.1), Vector3(0, 0.9, 0))
	_yard(root)
	return root


## The house at a level: 1 cabin, 2 cottage, 3 farmhouse. All fit the same 3 x 3 footprint,
## door at the front (+Z).
static func house(level: int) -> Node3D:
	match level:
		2: return cottage_house()
		3: return farmhouse()
	return cabin()


static func _gable_roof(root: Node3D, w: float, depth: float, h: float, y: float, roof_m: Material, wall_m: Material) -> void:
	var roof := MeshInstance3D.new()
	var pm := PrismMesh.new()
	pm.size = Vector3(depth + 0.4, h + 0.1, w + 0.25)
	roof.mesh = pm
	roof.material_override = roof_m
	roof.rotation.y = PI / 2.0
	roof.position = Vector3(0, y + h * 0.5, 0)
	root.add_child(roof)
	var gable := MeshInstance3D.new()
	var gm := PrismMesh.new()
	gm.size = Vector3(depth - 0.04, h - 0.1, w + 0.02)
	gable.mesh = gm
	gable.material_override = wall_m
	gable.rotation.y = PI / 2.0
	gable.position = Vector3(0, y + (h - 0.1) * 0.5, 0)
	root.add_child(gable)


## Where smoke comes out (Ambience finds these by name).
static func chimney_marker(root: Node3D, pos: Vector3) -> void:
	var m := Marker3D.new()
	m.name = "ChimneyTop"
	m.position = pos
	root.add_child(m)


static func _window(root: Node3D, pos: Vector3, w: float, h: float, trim: Material, shutters: Material = null, side := false, yaw := 0.0) -> void:
	if side:
		yaw = PI / 2.0
	var glass := mat("9fd3e8", 0.15)
	var a := _box(root, Vector3(w + 0.1, h + 0.1, 0.05), pos, trim)
	var b := _box(root, Vector3(w, h, 0.06), pos + Vector3(0, 0, 0.01), glass)
	var c := _box(root, Vector3(0.03, h, 0.07), pos + Vector3(0, 0, 0.015), trim)
	var nodes: Array = [a, b, c]
	if shutters:
		for sx in [-1, 1]:
			nodes.append(_box(root, Vector3(w * 0.45, h + 0.06, 0.04), pos + Vector3(sx * (w * 0.5 + w * 0.28), 0, 0.0), shutters))
	if yaw != 0.0: # turn a front window to face another wall (PI / 2 = +X, PI = back)
		for n in nodes:
			var o: Vector3 = n.position - pos
			n.position = pos + o.rotated(Vector3.UP, yaw)
			n.rotation.y = yaw


## A cottage: cream walls, a front porch with a little roof, a bay window, window boxes
## and a stone chimney.
static func cottage_house() -> Node3D:
	var root := Node3D.new()
	root.name = "Cottage"
	var art := art_model("house_cottage", "f1e2c2")
	if art:
		root.add_child(art)
		_body(root, Vector3(2.6, 1.8, 2.0), Vector3(0, 0.9, -0.1))
		barrel(root, Vector3(1.1, 0, -1.3), 0.16)
		crate(root, Vector3(-1.05, 0.12, -1.3), 0.24, 0.3)
		return root
	var wall := mat("f1e2c2")
	var roof_m := mat("6d4c3d")
	var trim := mat("fbf6ec")
	var stone := mat("9c958c", 0.95)
	var shut := mat("5f8a6a")
	_box(root, Vector3(2.7, 0.18, 2.05), Vector3(0, 0.09, -0.1), stone)
	_box(root, Vector3(2.5, 1.3, 1.85), Vector3(0, 0.83, -0.1), wall)
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			_box(root, Vector3(0.1, 1.34, 0.1), Vector3(sx * 1.25, 0.85, -0.1 + sz * 0.92), trim)
	_gable_roof(root, 2.5, 1.85, 1.0, 1.48, roof_m, wall)
	# Dormer on the front slope.
	_box(root, Vector3(0.6, 0.45, 0.5), Vector3(0.45, 1.95, 0.25), wall)
	var dr := MeshInstance3D.new()
	var dm := PrismMesh.new()
	dm.size = Vector3(0.78, 0.3, 0.62)
	dr.mesh = dm
	dr.material_override = roof_m
	dr.position = Vector3(0.45, 2.32, 0.27)
	root.add_child(dr)
	_window(root, Vector3(0.45, 1.97, 0.51), 0.3, 0.26, trim)
	# Door and porch.
	_box(root, Vector3(0.48, 0.84, 0.06), Vector3(-0.35, 0.6, 0.83), mat("3f6f8f"))
	_ball(root, 0.03, Vector3(-0.17, 0.6, 0.87), mat("e3c26a", 0.3))
	_box(root, Vector3(2.5, 0.1, 0.55), Vector3(0, 0.12, 1.07), mat("b58a5e"))
	_box(root, Vector3(0.7, 0.06, 0.3), Vector3(-0.35, 0.03, 1.45), mat("b58a5e"))
	for px in [-1.18, 1.18]:
		_box(root, Vector3(0.08, 0.95, 0.08), Vector3(px, 0.62, 1.3), trim)
	var pr := _box(root, Vector3(2.62, 0.06, 0.66), Vector3(0, 1.14, 1.1), roof_m)
	pr.rotation.x = 0.22
	# Bay window on the right of the door, with a flower box.
	_box(root, Vector3(0.8, 0.62, 0.22), Vector3(0.55, 0.8, 0.86), wall)
	_box(root, Vector3(0.9, 0.06, 0.3), Vector3(0.55, 1.14, 0.87), roof_m)
	_window(root, Vector3(0.55, 0.82, 0.98), 0.6, 0.42, trim)
	_box(root, Vector3(0.74, 0.12, 0.14), Vector3(0.55, 0.46, 1.04), mat("8a5a36"))
	for k in 5:
		_ball(root, 0.055, Vector3(0.27 + k * 0.14, 0.55, 1.05), mat(["e86a8a", "f2c94c", "f6f1e7", "e86a8a", "b78ad6"][k], 0.7))
	# Side windows with shutters, chimney.
	_window(root, Vector3(1.26, 0.85, -0.1), 0.42, 0.42, trim, shut, true)
	_box(root, Vector3(0.36, 1.1, 0.36), Vector3(-0.85, 2.1, -0.45), stone)
	_box(root, Vector3(0.42, 0.08, 0.42), Vector3(-0.85, 2.66, -0.45), mat("7d766e"))
	chimney_marker(root, Vector3(-0.85, 2.72, -0.45))
	for wx in [-0.6, 0.6]:
		_window(root, Vector3(wx, 0.85, -1.04), 0.42, 0.42, trim, shut, false, PI)
	_window(root, Vector3(-1.26, 0.85, -0.1), 0.42, 0.42, trim, shut, false, -PI / 2.0)
	_body(root, Vector3(2.6, 1.8, 2.0), Vector3(0, 0.9, -0.1))
	# Barrels and a woodpile out back.
	barrel(root, Vector3(1.1, 0, -1.3), 0.16)
	crate(root, Vector3(-1.05, 0.12, -1.3), 0.24, 0.3)
	return root


## A farmhouse: two storeys, white clapboard, a long front porch with a railing, rows of
## windows, a red roof and two chimneys.

## build-8x (Marlon): the front yard, the 2 tiles in front of the house (local z 1.5 to 3.5):
## a stepping-stone path to the gate, flower beds along the sides, round bushes, two small
## trees, and from the cottage on a white picket fence round it (the farmhouse adds a birdbath).
static func front_yard(root: Node3D, level: int, depth := 2) -> void:
	var L := float(clampi(depth, 1, 2)) # rows of tiles: 1 (half a yard) or 2
	var yard := Node3D.new()
	yard.name = "FrontYard"
	root.add_child(yard)
	var stone := mat("bdb3a4", 0.95)
	for k in int(3 * L):
		var st := _cyl(yard, 0.16, 0.17, 0.03, Vector3(0.06 * (1 if k % 2 == 0 else -1), 0.015, 1.72 + k * 0.33), stone)
		st.rotation.y = k * 0.7
	var wood := mat("8a5a36")
	var soil := mat("6b4a2e")
	var blooms := ["e86a8a", "f2c94c", "f6f1e7", "b57edc", "f08a4b"]
	for sx in [-1, 1]:
		var bx: float = sx * 0.98
		var bz := 1.5 + L * 0.5 + (0.05 if L > 1.0 else 0.1)
		var blen := 0.6 * L
		_box(yard, Vector3(0.5, 0.12, blen), Vector3(bx, 0.06, bz), wood)
		_box(yard, Vector3(0.42, 0.125, blen - 0.08), Vector3(bx, 0.065, bz), soil)
		for k in int(4 * L):
			var fx: float = bx + (0.1 if k % 2 == 0 else -0.1)
			var fz := bz - blen * 0.5 + 0.08 + k * 0.14
			_ball(yard, 0.05, Vector3(fx, 0.17, fz), mat("5aa83c", 0.9, "leafsGreen"))
			_ball(yard, 0.035, Vector3(fx, 0.22, fz), mat(blooms[(k + (0 if sx < 0 else 2)) % blooms.size()], 0.7))
		var bush := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.2
		sm.height = 0.32
		sm.material = mat("4f9a3a", 0.9, "leafsGreen")
		bush.mesh = sm
		bush.position = Vector3(sx * 1.15, 0.15, 1.75)
		yard.add_child(bush)
		var t := tree(7 if sx < 0 else 3)
		t.scale = Vector3.ONE * 0.38
		t.position = Vector3(sx * 1.12, 0, 1.5 + L - 0.28)
		if L < 2.0:
			t.scale = Vector3.ONE * 0.3
		yard.add_child(t)
	if level >= 3:
		var bb := 1.5 + L - 0.5
		_cyl(yard, 0.06, 0.08, 0.32, Vector3(-0.5, 0.16, bb), stone)
		_cyl(yard, 0.17, 0.12, 0.06, Vector3(-0.5, 0.35, bb), stone)
		_cyl(yard, 0.14, 0.14, 0.01, Vector3(-0.5, 0.385, bb), mat("8fc6dc", 0.2))
	if level >= 2:
		picket_fence(yard, 1.45 + L, 1.05, 1.46, 0.45)


## build-8u: a white picket fence round the front yard of the cottage and farmhouse, inside the
## house's own 3 × 3 plot (so walking paths don't change), with an open gate at the door.
static func picket_fence(root: Node3D, front := 1.47, back := 1.0, side := 1.46, gate := 0.55) -> void:
	var white := mat("f6f2ea", 0.7)
	var runs := [[Vector3(-side, 0, front), Vector3(-gate, 0, front)], [Vector3(gate, 0, front), Vector3(side, 0, front)],
		[Vector3(-side, 0, back), Vector3(-side, 0, front)], [Vector3(side, 0, back), Vector3(side, 0, front)]]
	for r in runs:
		var a: Vector3 = r[0]
		var b: Vector3 = r[1]
		var n := maxi(1, int(a.distance_to(b) / 0.13))
		for k in n + 1:
			var p := a.lerp(b, float(k) / n)
			_box(root, Vector3(0.04, 0.3, 0.025), p + Vector3(0, 0.15, 0), white)
			_box(root, Vector3(0.028, 0.028, 0.026), p + Vector3(0, 0.31, 0), white)
		for y in [0.1, 0.22]:
			var rail := _box(root, Vector3(a.distance_to(b) + 0.04, 0.03, 0.02), (a + b) * 0.5 + Vector3(0, y, -0.02 if a.z == b.z else 0.0), white)
			if a.x == b.x:
				rail.rotation.y = PI / 2.0
	# Gate posts.
	for gx in [-gate, gate]:
		_box(root, Vector3(0.06, 0.38, 0.06), Vector3(gx, 0.19, front), white)


static func farmhouse() -> Node3D:
	var root := Node3D.new()
	root.name = "Farmhouse"
	var art := art_model("house_farmhouse", "f4efe6")
	if art:
		root.add_child(art)
		_body(root, Vector3(2.7, 2.6, 1.95), Vector3(0, 1.3, -0.2))
		barrel(root, Vector3(1.15, 0, -1.3), 0.16)
		return root
	var wall := mat("f4efe6")
	var roof_m := mat("a2483a")
	var trim := mat("ffffff")
	var stone := mat("9c958c", 0.95)
	var shut := mat("3d5a73")
	_box(root, Vector3(2.75, 0.2, 2.0), Vector3(0, 0.1, -0.2), stone)
	_box(root, Vector3(2.55, 2.2, 1.8), Vector3(0, 1.3, -0.2), wall)
	# Clapboard lines.
	var line_m := mat("e2dccf")
	for k in 9:
		_box(root, Vector3(2.57, 0.02, 1.82), Vector3(0, 0.38 + k * 0.24, -0.2), line_m)
	_box(root, Vector3(2.6, 0.08, 1.85), Vector3(0, 1.32, -0.2), trim) # between floors
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			_box(root, Vector3(0.1, 2.24, 0.1), Vector3(sx * 1.27, 1.32, -0.2 + sz * 0.9), trim)
	_gable_roof(root, 2.55, 1.8, 0.95, 2.4, roof_m, wall)
	# Front: door with a transom, windows on both floors.
	_box(root, Vector3(0.5, 0.9, 0.06), Vector3(0, 0.66, 0.71), mat("6b3a2e"))
	_box(root, Vector3(0.5, 0.16, 0.06), Vector3(0, 1.18, 0.71), mat("9fd3e8", 0.15))
	_ball(root, 0.03, Vector3(0.17, 0.66, 0.75), mat("e3c26a", 0.3))
	for wx in [-0.8, 0.8]:
		_window(root, Vector3(wx, 0.8, 0.71), 0.4, 0.55, trim, shut)
	for wx in [-0.8, 0.0, 0.8]:
		_window(root, Vector3(wx, 1.85, 0.71), 0.36, 0.5, trim, shut)
	_window(root, Vector3(1.28, 0.8, -0.2), 0.4, 0.55, trim, null, true)
	_window(root, Vector3(1.28, 1.85, -0.2), 0.36, 0.5, trim, null, true)
	# Porch: deck, posts, railing, roof.
	_box(root, Vector3(2.7, 0.12, 0.72), Vector3(0, 0.14, 1.06), mat("b58a5e"))
	_box(root, Vector3(0.7, 0.07, 0.3), Vector3(0, 0.04, 1.55), mat("b58a5e"))
	for px in [-1.3, -0.4, 0.4, 1.3]:
		_box(root, Vector3(0.08, 1.0, 0.08), Vector3(px, 0.68, 1.36), trim)
	for seg in [[-0.85, 0.9], [0.85, 0.9]]:
		_box(root, Vector3(seg[1], 0.05, 0.05), Vector3(seg[0], 0.55, 1.36), trim)
		for k in 6:
			_box(root, Vector3(0.025, 0.32, 0.025), Vector3(seg[0] - seg[1] * 0.5 + 0.08 + k * 0.15, 0.37, 1.36), trim)
	var pr := _box(root, Vector3(2.82, 0.06, 0.86), Vector3(0, 1.22, 1.12), roof_m)
	pr.rotation.x = 0.2
	# A rocking chair and a pot on the porch.
	_box(root, Vector3(0.24, 0.04, 0.24), Vector3(-0.85, 0.36, 1.05), mat("8a5a36"))
	_box(root, Vector3(0.24, 0.3, 0.04), Vector3(-0.85, 0.52, 0.94), mat("8a5a36"))
	_cyl(root, 0.1, 0.08, 0.16, Vector3(0.85, 0.28, 1.1), mat("b8643c"))
	_ball(root, 0.12, Vector3(0.85, 0.42, 1.1), mat("6cbd45", 0.9))
	for cx in [-0.8, 0.8]:
		_box(root, Vector3(0.32, 0.9, 0.32), Vector3(cx, 3.05, -0.55), mat("a0503a"))
		chimney_marker(root, Vector3(cx, 3.52, -0.55))
	for wx in [-0.8, 0.8]:
		for wy in [0.8, 1.85]:
			_window(root, Vector3(wx, wy, -1.11), 0.38, 0.5, trim, shut, false, PI)
	_box(root, Vector3(0.48, 0.86, 0.06), Vector3(0, 0.64, -1.12), mat("6b3a2e"))
	_box(root, Vector3(0.7, 0.07, 0.3), Vector3(0, 0.04, -1.3), mat("b58a5e"))
	for wy in [0.8, 1.85]:
		_window(root, Vector3(-1.28, wy, -0.2), 0.38, 0.5, trim, null, false, -PI / 2.0)
	_body(root, Vector3(2.7, 2.6, 1.95), Vector3(0, 1.3, -0.2))
	barrel(root, Vector3(1.15, 0, -1.3), 0.16)
	return root


## Lived-in bits around the cabin, inside its 3 x 3 footprint: flower pots by the step,
## barrels and crates out back, a woodpile on one side.
static func _yard(root: Node3D) -> void:
	var pot := mat("b8643c")
	for sx in [-0.62, 0.62]:
		_cyl(root, 0.11, 0.08, 0.16, Vector3(sx, 0.08, 1.3), pot)
		var bloom := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.12
		sm.height = 0.18
		sm.radial_segments = 7
		sm.rings = 3
		sm.material = mat("6cbd45", 0.9, "leafsGreen")
		bloom.mesh = sm
		bloom.position = Vector3(sx, 0.22, 1.3)
		root.add_child(bloom)
		for k in 3:
			_ball(root, 0.035, Vector3(sx + [-0.06, 0.05, 0.0][k], 0.3, 1.3 + [0.02, 0.04, -0.06][k]), mat(["e86a8a", "f2c94c", "f6f1e7"][k], 0.7))
	# Barrels and a crate stack behind the cabin.
	for b in [[Vector3(1.1, 0, -1.28), 0.17], [Vector3(0.78, 0, -1.3), 0.15]]:
		barrel(root, b[0], b[1])
	crate(root, Vector3(-1.0, 0.13, -1.28), 0.26, 0.3)
	crate(root, Vector3(-1.0, 0.36, -1.28), 0.2, -0.2)
	crate(root, Vector3(-0.72, 0.11, -1.3), 0.22, 0.1)
	# Woodpile against the east wall.
	var log_m := mat("8a5a36")
	var end_m := mat("d9b07a")
	for k in 5:
		var y := 0.07 + (0.12 if k >= 3 else 0.0)
		var z := -0.45 + (k % 3) * 0.14 + (0.07 if k >= 3 else 0.0)
		var mi := _cyl(root, 0.065, 0.065, 0.5, Vector3(1.31, y, z), log_m)
		mi.rotation.z = PI / 2.0
		for ex in [-0.25, 0.25]:
			var cap := _cyl(root, 0.06, 0.06, 0.01, Vector3(1.31 + ex, y, z), end_m)
			cap.rotation.z = PI / 2.0


static func _cyl(parent: Node3D, top: float, bottom: float, h: float, pos: Vector3, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	c.radial_segments = 10
	c.rings = 1
	mi.mesh = c
	mi.material_override = m
	mi.position = pos
	parent.add_child(mi)
	return mi


static func _ball(parent: Node3D, r: float, pos: Vector3, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 6
	sm.rings = 3
	mi.mesh = sm
	mi.material_override = m
	mi.position = pos
	parent.add_child(mi)
	return mi


## A wooden barrel with two iron hoops, standing on the ground at `pos`.
static func barrel(parent: Node3D, pos: Vector3, r := 0.17) -> void:
	var h := r * 2.4
	_cyl(parent, r * 0.88, r * 0.88, h, pos + Vector3(0, h * 0.5, 0), mat("9a6536"))
	_cyl(parent, r, r, h * 0.55, pos + Vector3(0, h * 0.5, 0), mat("a8703e"))
	for y in [0.2, 0.8]:
		_cyl(parent, r * 0.93, r * 0.93, 0.025, pos + Vector3(0, h * y, 0), mat("4a4a4f", 0.5))
	_cyl(parent, r * 0.8, r * 0.8, 0.01, pos + Vector3(0, h + 0.002, 0), mat("c49a66"))


## A slatted wooden crate (a cube of side `s`) centred at `pos`.
static func crate(parent: Node3D, pos: Vector3, s := 0.26, rot := 0.0) -> void:
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = rot
	parent.add_child(root)
	_box(root, Vector3(s, s, s), Vector3.ZERO, mat("c79a5e"))
	var slat := mat("9a6e3e")
	for sy in [-1, 1]:
		_box(root, Vector3(s + 0.01, 0.035, s + 0.01), Vector3(0, sy * (s * 0.5 - 0.02), 0), slat)
	for sx in [-1, 1]:
		_box(root, Vector3(0.035, s + 0.01, s + 0.01), Vector3(sx * (s * 0.5 - 0.02), 0, 0), slat)


## A round hay bale lying on its side.
static func hay_bale(parent: Node3D, pos: Vector3, rot := 0.0, r := 0.3) -> void:
	var mi := _cyl(parent, r, r, r * 1.25, pos + Vector3(0, r, 0), mat("e2bd5c", 0.95))
	mi.rotation = Vector3(PI / 2.0, rot, 0)
	var swirl := mat("c99f45", 0.95)
	for side in [-1, 1]:
		var cap := MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = r * 0.55
		c.bottom_radius = r * 0.55
		c.height = 0.01
		c.radial_segments = 10
		cap.mesh = c
		cap.material_override = swirl
		cap.position = Vector3(0, side * r * 0.63, 0)
		mi.add_child(cap)


## An old stone well with a little roof and a bucket. Sits on one build tile.
static func well() -> Node3D:
	var q := q_model("q_well.glb", 0.56, "b8473a")
	if q:
		var r := Node3D.new()
		r.name = "Well"
		r.add_child(q)
		_body(r, Vector3(0.75, 0.8, 0.75), Vector3(0, 0.4, 0))
		return r
	var root := Node3D.new()
	root.name = "Well"
	var stone := mat("a39b90", 0.95)
	var dark := mat("8a8277", 0.95)
	for k in 10:
		var a := k * TAU / 10.0
		var b := _box(root, Vector3(0.18, 0.42, 0.13), Vector3(cos(a) * 0.3, 0.21, sin(a) * 0.3), stone if k % 2 == 0 else dark)
		b.rotation.y = -a + PI / 2.0
	_cyl(root, 0.26, 0.26, 0.02, Vector3(0, 0.36, 0), mat("3f6f86", 0.1))
	var wood := mat("8a5a36")
	for sx in [-0.34, 0.34]:
		_box(root, Vector3(0.07, 0.75, 0.07), Vector3(sx, 0.78, 0), wood)
	var bar := _cyl(root, 0.03, 0.03, 0.72, Vector3(0, 0.98, 0), mat("6b4428"))
	bar.rotation.z = PI / 2.0
	_box(root, Vector3(0.01, 0.3, 0.01), Vector3(0.05, 0.82, 0), mat("d9c7a0"))
	barrel(root, Vector3(0.05, 0.6, 0), 0.07)
	var roof: Material = _look("M_RoofWood")
	for side in [-1, 1]:
		var r := _box(root, Vector3(0.95, 0.04, 0.42), Vector3(0, 1.26, side * 0.17), roof if roof else mat("8a5a34"))
		r.rotation.x = side * 0.55
	_body(root, Vector3(0.75, 0.8, 0.75), Vector3(0, 0.4, 0))
	return root


## Greenhouse walls, in the greenhouse's own space (door at +Z): [centre, half size x/z].
const GREENHOUSE_WALLS := [
	[Vector3(0, 0, -1.95), Vector2(2.0, 0.07)], [Vector3(-1.95, 0, 0), Vector2(0.07, 2.0)],
	[Vector3(1.95, 0, 0), Vector2(0.07, 2.0)],
	[Vector3(-1.22, 0, 1.95), Vector2(0.78, 0.07)], [Vector3(1.22, 0, 1.95), Vector2(0.78, 0.07)],
]


## A glass greenhouse (4 x 4 tiles): white frame, glass walls and a gabled glass roof over a
## 3 x 3 planting bed, door at the front (+Z).
static func greenhouse() -> Node3D:
	var root := Node3D.new()
	root.name = "Greenhouse"
	if not _mats.has("glass"):
		var g := StandardMaterial3D.new()
		g.albedo_color = Color(0.78, 0.92, 0.96, 0.22)
		g.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		g.roughness = 0.05
		g.metallic_specular = 0.9
		g.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mats["glass"] = g
	var glass: Material = _mats["glass"]
	var frame := mat("f3ead8")
	_box(root, Vector3(4.0, 0.04, 4.0), Vector3(0, 0.02, 0), mat("a39b90", 0.95))
	var bed := field_bed(3, 3)
	bed.position = Vector3(-1.5, 0.0, -1.5)
	root.add_child(bed)
	var h := 1.35
	# Everything above knee height lives under "Upper", so it can fade away while you work inside.
	var upper := Node3D.new()
	upper.name = "Upper"
	root.add_child(upper)
	# Walls: glass panes between white posts; the door gap at the front.
	for w in GREENHOUSE_WALLS:
		var c: Vector3 = w[0]
		var half: Vector2 = w[1]
		_box(upper, Vector3(half.x * 2.0, h, half.y * 2.0 - 0.1), c + Vector3(0, 0.12 + h * 0.5, 0), glass)
		_box(upper, Vector3(half.x * 2.0 + 0.04, 0.06, half.y * 2.0), c + Vector3(0, 0.12 + h, 0), frame)
		_box(root, Vector3(half.x * 2.0 + 0.04, 0.08, half.y * 2.0), c + Vector3(0, 0.16, 0), frame)
	for x in [-1.95, -0.95, 0.0, 0.95, 1.95]:
		for z in [-1.95, 1.95]:
			if z > 0 and absf(x) < 0.4:
				continue
			_box(upper, Vector3(0.07, h, 0.07), Vector3(x, 0.12 + h * 0.5, z), frame)
	for z in [-0.95, 0.0, 0.95]:
		for x in [-1.95, 1.95]:
			_box(upper, Vector3(0.07, h, 0.07), Vector3(x, 0.12 + h * 0.5, z), frame)
	for x in [-0.45, 0.45]:
		_box(upper, Vector3(0.09, h + 0.05, 0.09), Vector3(x, 0.12 + h * 0.5, 1.95), frame)
	_box(upper, Vector3(0.99, 0.09, 0.09), Vector3(0, 0.12 + h, 1.95), frame)
	# Gabled glass roof, ridge front to back.
	var top := 0.12 + h
	for s in [-1, 1]:
		var r := _box(upper, Vector3(2.16, 0.03, 4.08), Vector3(s * 1.0, top + 0.38, 0), glass)
		r.rotation.z = -s * 0.38
		for z in [-2.0, -1.0, 0.0, 1.0, 2.0]:
			var rb := _box(upper, Vector3(2.16, 0.05, 0.06), Vector3(s * 1.0, top + 0.4, z), frame)
			rb.rotation.z = -s * 0.38
	_box(upper, Vector3(0.1, 0.1, 4.12), Vector3(0, top + 0.78, 0), frame)
	# Gable ends: triangles of glass.
	for z in [-1.98, 1.98]:
		var tri := MeshInstance3D.new()
		var pm := PrismMesh.new()
		pm.size = Vector3(4.0, 0.78, 0.03)
		tri.mesh = pm
		tri.material_override = glass
		tri.position = Vector3(0, top + 0.39, z)
		upper.add_child(tri)
	# A few pots and a watering can by the door.
	for k in 3:
		_cyl(root, 0.08, 0.06, 0.13, Vector3(-1.75 + k * 0.17, 0.19, 1.72), mat("b8643c"))
		_ball(root, 0.08, Vector3(-1.75 + k * 0.17, 0.3, 1.72), mat("5fae3d", 0.9))
	for w in GREENHOUSE_WALLS:
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(w[1].x * 2.0, 1.4, w[1].y * 2.0)
		cs.shape = bs
		cs.position = w[0] + Vector3(0, 0.7, 0)
		body.add_child(cs)
		root.add_child(body)
	return root


## Stable (2 x 2): a little red-brown wooden stable with a Dutch door, a hay rack and a
## lantern; door at the front (+Z).
static func stable() -> Node3D:
	var q := q_model("q_openbarn.glb", 0.28, "9a5a3a")
	if q:
		var r := Node3D.new()
		r.name = "Stable"
		r.add_child(q)
		hay_bale(r, Vector3(0.55, 0, 0.2), 0.2, 0.22)
		_body(r, Vector3(1.6, 1.4, 1.6), Vector3(0, 0.7, -0.05))
		return r
	var root := Node3D.new()
	root.name = "Stable"
	var wall := mat("9a5a3a")
	var trim := mat("f3ead8")
	var roof_m := mat("5a4a40")
	_box(root, Vector3(1.8, 0.1, 1.6), Vector3(0, 0.05, -0.05), mat("a39b90", 0.95))
	_box(root, Vector3(1.7, 1.0, 1.4), Vector3(0, 0.6, -0.1), wall)
	for k in 6:
		_box(root, Vector3(1.72, 0.02, 1.42), Vector3(0, 0.2 + k * 0.16, -0.1), mat("8a4e32"))
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			_box(root, Vector3(0.08, 1.04, 0.08), Vector3(sx * 0.85, 0.62, -0.1 + sz * 0.7), trim)
	var roof := MeshInstance3D.new()
	var pm := PrismMesh.new()
	pm.size = Vector3(2.0, 0.55, 1.75)
	roof.mesh = pm
	roof.material_override = roof_m
	roof.position = Vector3(0, 1.38, -0.1)
	root.add_child(roof)
	# Dutch door: bottom half shut, top half open with a dark inside.
	_box(root, Vector3(0.6, 0.42, 0.05), Vector3(0, 0.31, 0.62), mat("6b3a2e"))
	_box(root, Vector3(0.6, 0.4, 0.04), Vector3(0, 0.74, 0.6), mat("2a1d16"))
	for x in [-0.32, 0.32]:
		_box(root, Vector3(0.05, 0.9, 0.07), Vector3(x, 0.55, 0.63), trim)
	_box(root, Vector3(0.7, 0.06, 0.07), Vector3(0, 0.98, 0.63), trim)
	_box(root, Vector3(0.66, 0.05, 0.07), Vector3(0, 0.52, 0.64), trim).rotation.z = 0.6
	# Hay rack and a horseshoe over the door.
	_box(root, Vector3(0.5, 0.3, 0.2), Vector3(0.6, 0.4, 0.72), mat("e8c45a", 0.9))
	var shoe := _cyl(root, 0.07, 0.07, 0.02, Vector3(0, 1.08, 0.64), mat("b9b2a6", 0.4))
	shoe.rotation.x = PI / 2.0
	_body(root, Vector3(1.8, 1.4, 1.5), Vector3(0, 0.7, -0.1))
	return root


## Preserves jar (1 x 1): a big glass jar with a checked cloth lid on a little wooden bench.
static func preserves() -> Node3D:
	var root := Node3D.new()
	root.name = "Preserves"
	var wood := mat("a8754a")
	_box(root, Vector3(0.8, 0.06, 0.6), Vector3(0, 0.32, 0), wood)
	for sx in [-0.34, 0.34]:
		for sz in [-0.24, 0.24]:
			_box(root, Vector3(0.06, 0.32, 0.06), Vector3(sx, 0.16, sz), wood)
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.85, 0.95, 0.9, 0.45)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.1
	_cyl(root, 0.2, 0.22, 0.42, Vector3(-0.08, 0.56, 0), mat("d9653b", 0.7)) # what's inside
	_cyl(root, 0.24, 0.25, 0.5, Vector3(-0.08, 0.6, 0), glass)
	_cyl(root, 0.27, 0.27, 0.06, Vector3(-0.08, 0.87, 0), mat("e2574c", 0.8)) # cloth lid
	_cyl(root, 0.255, 0.255, 0.03, Vector3(-0.08, 0.83, 0), mat("f6f1e7", 0.8))
	for k in 2: # little jars waiting
		_cyl(root, 0.06, 0.065, 0.13, Vector3(0.24, 0.42, -0.12 + k * 0.2), mat("f2c94c", 0.5))
		_cyl(root, 0.065, 0.065, 0.03, Vector3(0.24, 0.5, -0.12 + k * 0.2), mat("e2574c", 0.8))
	_body(root, Vector3(0.8, 0.9, 0.6), Vector3(0, 0.45, 0))
	return root


## Mill (2 x 2): a round stone tower with a cap and four canvas sails.
static func mill() -> Node3D:
	var q := q_model("q_towerwindmill.glb", 0.3, "b8473a")
	if q:
		var r := Node3D.new()
		r.name = "Mill"
		r.add_child(q)
		_box(r, Vector3(0.5, 0.3, 0.3), Vector3(0.75, 0.15, 0.75), mat("e8d6a4")) # flour sacks
		_body(r, Vector3(1.5, 1.6, 1.5), Vector3(0, 0.8, 0))
		return r
	var root := Node3D.new()
	root.name = "Mill"
	var stone := mat("d8cfc0", 0.95)
	_cyl(root, 0.62, 0.78, 1.6, Vector3(0, 0.8, 0), stone)
	for k in 3:
		_cyl(root, 0.64 + (2 - k) * 0.05, 0.64 + (2 - k) * 0.05, 0.05, Vector3(0, 0.4 + k * 0.5, 0), mat("b9ae9c", 0.95))
	var cap := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.05
	cm.bottom_radius = 0.72
	cm.height = 0.6
	cap.mesh = cm
	cap.material_override = mat("7a4a35")
	cap.position = Vector3(0, 1.9, 0)
	root.add_child(cap)
	_box(root, Vector3(0.42, 0.66, 0.06), Vector3(0, 0.35, 0.72), mat("8a5a36")) # door
	_window(root, Vector3(0, 1.2, 0.66), 0.24, 0.24, mat("f4ecdc"))
	# Sails on the front, tilted.
	var hub := Node3D.new()
	hub.position = Vector3(0, 1.75, 0.78)
	hub.rotation.z = 0.35
	root.add_child(hub)
	_cyl(hub, 0.08, 0.08, 0.16, Vector3.ZERO, mat("5a3a22")).rotation.x = PI / 2.0
	for k in 4:
		var arm := Node3D.new()
		arm.rotation.z = k * PI / 2.0
		hub.add_child(arm)
		_box(arm, Vector3(0.05, 1.0, 0.04), Vector3(0, 0.55, 0.02), mat("8a5a36"))
		_box(arm, Vector3(0.22, 0.78, 0.02), Vector3(0.12, 0.6, 0.04), mat("f3ead8", 0.8))
	_box(root, Vector3(0.5, 0.3, 0.3), Vector3(0.75, 0.15, 0.5), mat("e8d6a4")) # flour sacks
	_body(root, Vector3(1.5, 1.6, 1.5), Vector3(0, 0.8, 0))
	return root


## Cheese press (1 x 1): a wooden frame with a big screw and a wheel, a round of cheese below.
static func press() -> Node3D:
	var root := Node3D.new()
	root.name = "Press"
	var wood := mat("9a6a40")
	_box(root, Vector3(0.7, 0.1, 0.6), Vector3(0, 0.05, 0), wood)
	for sx in [-0.28, 0.28]:
		_box(root, Vector3(0.08, 0.95, 0.12), Vector3(sx, 0.5, 0), wood)
	_box(root, Vector3(0.7, 0.1, 0.16), Vector3(0, 0.98, 0), wood)
	_cyl(root, 0.03, 0.03, 0.55, Vector3(0, 0.75, 0), mat("6b6b6b", 0.4)) # screw
	var wheel := _cyl(root, 0.18, 0.18, 0.03, Vector3(0, 1.08, 0), mat("6b6b6b", 0.4))
	wheel.rotation.x = 0.0
	_box(root, Vector3(0.4, 0.05, 0.3), Vector3(0, 0.46, 0), wood) # plate
	_cyl(root, 0.16, 0.16, 0.18, Vector3(0, 0.2, 0), mat("f2d36b", 0.6)) # cheese
	_cyl(root, 0.12, 0.12, 0.1, Vector3(0.24, 0.1, 0.2), mat("f2d36b", 0.6))
	_body(root, Vector3(0.7, 1.0, 0.6), Vector3(0, 0.5, 0))
	return root


## A decoration on one tile (centred, front = +Z).
static func ornament(kind: String, seed_v: int) -> Node3D:
	var root := Node3D.new()
	root.name = "Ornament"
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	match kind:
		"windpump":
			var q := q_model("q_windmill.glb", 0.24)
			if q:
				root.add_child(q)
		"watertower":
			var q := q_model("q_watertower.glb", 0.3)
			if q:
				root.add_child(q)
		"apple":
			var t := tree(1)
			t.scale = Vector3.ONE * 0.8
			root.add_child(t)
			var red := mat("d23a32", 0.5)
			for k in 9:
				var a := rng.randf() * TAU
				var y := rng.randf_range(0.82, 1.25)
				var rr := rng.randf_range(0.42, 0.5)
				_ball(root, 0.06, Vector3(cos(a) * rr, y, sin(a) * rr), red)
		"flowers":
			_box(root, Vector3(0.86, 0.08, 0.86), Vector3(0, 0.04, 0), mat("6e4a30", 0.98))
			var cols := ["e86a8a", "f2c94c", "f6f1e7", "b78ad6", "f28b2c"]
			for k in 14:
				var p := Vector3(rng.randf_range(-0.34, 0.34), 0.0, rng.randf_range(-0.34, 0.34))
				_cyl(root, 0.012, 0.012, 0.18, p + Vector3(0, 0.15, 0), mat("4f8a3f"))
				_ball(root, 0.055, p + Vector3(0, 0.26, 0), mat(cols[k % cols.size()], 0.7))
			for k in 5:
				_ball(root, 0.09, Vector3(rng.randf_range(-0.3, 0.3), 0.1, rng.randf_range(-0.3, 0.3)), mat("5fae3d", 0.9))
		"hedge":
			var hm := mat("4f9a3a", 0.95)
			_box(root, Vector3(0.9, 0.5, 0.5), Vector3(0, 0.27, 0), hm)
			for k in 4:
				_ball(root, 0.2, Vector3(-0.33 + k * 0.22, 0.48, rng.randf_range(-0.05, 0.05)), hm)
		"bench":
			var wood := mat("b07a48")
			var iron := mat("3a3a3a", 0.5)
			for k in 3:
				_box(root, Vector3(0.84, 0.04, 0.09), Vector3(0, 0.36, -0.1 + k * 0.1), wood)
			for k in 2:
				var bk := _box(root, Vector3(0.84, 0.07, 0.03), Vector3(0, 0.52 + k * 0.12, -0.2), wood)
				bk.rotation.x = -0.15
			for sx in [-0.38, 0.38]:
				_box(root, Vector3(0.04, 0.36, 0.3), Vector3(sx, 0.18, 0.0), iron)
				_box(root, Vector3(0.04, 0.34, 0.04), Vector3(sx, 0.55, -0.21), iron)
		"lamp":
			var iron2 := mat("2f3a33", 0.5)
			_cyl(root, 0.07, 0.1, 0.12, Vector3(0, 0.06, 0), iron2)
			_cyl(root, 0.035, 0.035, 1.5, Vector3(0, 0.8, 0), iron2)
			_box(root, Vector3(0.22, 0.03, 0.22), Vector3(0, 1.55, 0), iron2)
			var glow := StandardMaterial3D.new()
			glow.albedo_color = Color("fff1c1")
			glow.emission_enabled = true
			glow.emission = Color("ffd37a")
			glow.emission_energy_multiplier = 1.6
			_box(root, Vector3(0.16, 0.2, 0.16), Vector3(0, 1.67, 0), glow)
			var cap := MeshInstance3D.new()
			var pm := PrismMesh.new()
			pm.size = Vector3(0.26, 0.12, 0.26)
			cap.mesh = pm
			cap.material_override = iron2
			cap.position = Vector3(0, 1.83, 0)
			root.add_child(cap)
			var light := OmniLight3D.new()
			light.name = "LampLight"
			light.light_color = Color("ffcf7a")
			light.omni_range = 3.2
			light.light_energy = 0.0
			light.position = Vector3(0, 1.6, 0)
			root.add_child(light)
		"scarecrow":
			var straw := mat("e8c45a", 0.9)
			_cyl(root, 0.03, 0.03, 1.3, Vector3(0, 0.65, 0), mat("8a5a36"))
			_box(root, Vector3(0.9, 0.05, 0.05), Vector3(0, 1.0, 0), mat("8a5a36"))
			_box(root, Vector3(0.36, 0.42, 0.2), Vector3(0, 0.92, 0), mat("c8423a", 0.8)) # shirt
			_box(root, Vector3(0.3, 0.1, 0.18), Vector3(0, 0.66, 0), mat("4f6fa8", 0.8))
			for sx in [-0.42, 0.42]:
				_ball(root, 0.06, Vector3(sx, 1.0, 0), straw)
			_ball(root, 0.15, Vector3(0, 1.28, 0), mat("efe2c0", 0.9)) # sack head
			_cyl(root, 0.24, 0.24, 0.03, Vector3(0, 1.39, 0), straw) # hat brim
			_cyl(root, 0.12, 0.14, 0.14, Vector3(0, 1.46, 0), straw)
			for sx in [-0.05, 0.05]:
				_ball(root, 0.018, Vector3(sx, 1.3, 0.14), mat("3a3330"))
		"pethouse":
			# build-8k+: a red kennel with a white-trimmed pitched roof, a dark round-topped door
			# facing +z, a food bowl and the pet's name on a little board over the door.
			var wall := mat("b8473a", 0.8)
			var trim := mat("f4efe6", 0.8)
			_box(root, Vector3(0.62, 0.04, 0.62), Vector3(0, 0.02, 0), mat("8a5a36"))
			_box(root, Vector3(0.52, 0.4, 0.52), Vector3(0, 0.24, 0), wall)
			for sx in [-1.0, 1.0]:
				var r := _box(root, Vector3(0.36, 0.04, 0.66), Vector3(sx * 0.15, 0.53, 0), mat("6b4428", 0.85))
				r.rotation.z = -sx * 0.72
			_box(root, Vector3(0.05, 0.05, 0.68), Vector3(0, 0.66, 0), trim)
			# Gable fronts (triangles as two thin rotated boxes would show seams: use a prism).
			for sz in [-1.0, 1.0]:
				var g := MeshInstance3D.new()
				var pm := PrismMesh.new()
				pm.size = Vector3(0.52, 0.22, 0.02)
				g.mesh = pm
				g.material_override = wall
				g.position = Vector3(0, 0.55, sz * 0.25)
				root.add_child(g)
			_box(root, Vector3(0.2, 0.22, 0.02), Vector3(0, 0.15, 0.262), mat("2e221a"))
			_cyl(root, 0.1, 0.1, 0.02, Vector3(0, 0.26, 0.262), mat("2e221a")).rotation.x = PI / 2.0
			_box(root, Vector3(0.28, 0.08, 0.02), Vector3(0, 0.4, 0.27), trim)
			_cyl(root, 0.08, 0.06, 0.05, Vector3(0.22, 0.03, 0.4), mat("4f6fa8", 0.4))
			_cyl(root, 0.065, 0.065, 0.01, Vector3(0.22, 0.055, 0.4), mat("a86b3c"))
			var nb := Label3D.new()
			nb.name = "PetName"
			nb.text = str(Game.pet.get("name", "Pet"))
			nb.font = UiKit.font(true)
			nb.font_size = 40
			nb.outline_size = 0
			nb.modulate = Color("5a3a22")
			nb.pixel_size = minf(0.0022, 0.25 / maxf(1.0, UiKit.font(true).get_string_size(nb.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x))
			nb.position = Vector3(0, 0.4, 0.282)
			root.add_child(nb)
		"birdbath":
			var st := mat("cfc8bc", 0.95)
			_cyl(root, 0.16, 0.2, 0.08, Vector3(0, 0.04, 0), st)
			_cyl(root, 0.07, 0.09, 0.5, Vector3(0, 0.33, 0), st)
			_cyl(root, 0.32, 0.22, 0.1, Vector3(0, 0.62, 0), st)
			var water := mat("7fc4d8", 0.1)
			_cyl(root, 0.27, 0.27, 0.02, Vector3(0, 0.67, 0), water)
			_ball(root, 0.05, Vector3(0.18, 0.72, 0.04), mat("8a6a4a"))
			_ball(root, 0.03, Vector3(0.22, 0.76, 0.04), mat("8a6a4a"))
		"sapling":
			_cyl(root, 0.06, 0.09, 0.9, Vector3(0, 0.45, 0), mat("7a5236"))
			var blossom := mat("f4b6c8", 0.9)
			for k in 6:
				var a := k * TAU / 6.0
				_ball(root, 0.26, Vector3(cos(a) * 0.22, 1.05 + (k % 2) * 0.12, sin(a) * 0.22), blossom)
			_ball(root, 0.3, Vector3(0, 1.25, 0), mat("f8c9d6", 0.9))
			for k in 4:
				_ball(root, 0.04, Vector3(rng.randf_range(-0.4, 0.4), 0.02, rng.randf_range(-0.4, 0.4)), blossom)
	return root


## A field sprinkler on a short pipe (quality: a bigger head with four nozzles). Fits a crop tile.
static func sprinkler(quality: bool) -> Node3D:
	var root := Node3D.new()
	root.name = "Sprinkler"
	var metal := mat("9aa3ad", 0.4)
	var brass := mat("d9a441", 0.35)
	_cyl(root, 0.07, 0.09, 0.05, Vector3(0, 0.03, 0), mat("6b6f75", 0.6))
	_cyl(root, 0.025, 0.025, 0.26, Vector3(0, 0.16, 0), metal)
	if quality:
		_cyl(root, 0.075, 0.075, 0.06, Vector3(0, 0.3, 0), brass)
		for k in 4:
			var a := k * TAU / 4.0 + PI / 4.0
			var n := _cyl(root, 0.018, 0.018, 0.12, Vector3(cos(a) * 0.08, 0.31, sin(a) * 0.08), brass)
			n.rotation = Vector3(0, -a, PI / 2.0)
			n.rotation_order = EULER_ORDER_YXZ
		_ball(root, 0.035, Vector3(0, 0.36, 0), mat("5fb8dc", 0.1))
	else:
		_cyl(root, 0.05, 0.05, 0.05, Vector3(0, 0.3, 0), metal)
		var arm := _box(root, Vector3(0.16, 0.02, 0.025), Vector3(0, 0.34, 0), brass)
		arm.rotation.y = 0.6
	return root


## A farm silo: a tall round tower on a stone footing, banded, with a dome and a ladder
## (2 x 2 tiles).
static func silo() -> Node3D:
	var q := q_model("q_silo.glb", 0.36, "b8473a")
	if q:
		var r := Node3D.new()
		r.name = "Silo"
		r.add_child(q)
		hay_bale(r, Vector3(-0.6, 0, 0.75), 0.5, 0.2)
		_body(r, Vector3(1.3, 2.5, 1.3), Vector3(0, 1.25, 0))
		return r
	var root := Node3D.new()
	root.name = "Silo"
	_cyl(root, 0.78, 0.82, 0.16, Vector3(0, 0.08, 0), mat("a39b90", 0.95))
	_cyl(root, 0.62, 0.62, 2.3, Vector3(0, 1.31, 0), mat("dcd6cb", 0.7))
	for y in [0.55, 1.05, 1.55, 2.05]:
		_cyl(root, 0.635, 0.635, 0.05, Vector3(0, y, 0), mat("8f9aa3", 0.45))
	var dome := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.64
	sm.height = 0.9
	sm.is_hemisphere = true
	sm.radial_segments = 16
	sm.rings = 6
	dome.mesh = sm
	dome.material_override = mat("b8473a")
	dome.position.y = 2.45
	root.add_child(dome)
	_cyl(root, 0.08, 0.1, 0.14, Vector3(0, 2.92, 0), mat("8f9aa3", 0.45))
	# Ladder up the front.
	var rail := mat("6b6f75", 0.5)
	for sx in [-0.12, 0.12]:
		_box(root, Vector3(0.03, 2.2, 0.03), Vector3(sx, 1.25, 0.66), rail)
	for k in 9:
		_box(root, Vector3(0.24, 0.02, 0.025), Vector3(0, 0.3 + k * 0.24, 0.66), rail)
	# A little hay chute and a few bales at its foot.
	_box(root, Vector3(0.36, 0.3, 0.12), Vector3(0.38, 0.45, 0.56), mat("8a5a36"))
	hay_bale(root, Vector3(-0.55, 0, 0.7), 0.5, 0.2)
	_body(root, Vector3(1.3, 2.5, 1.3), Vector3(0, 1.25, 0))
	return root


## build-9c: the granary (our own model): a tall timber store on stone feet, with a grain chute.
static func granary() -> Node3D:
	var root := Node3D.new()
	root.name = "Granary"
	var art := art_model("granary", "b8473a")
	if art:
		root.add_child(art)
	else:
		_box(root, Vector3(2.2, 1.7, 1.8), Vector3(0, 1.0, 0), mat("b8473a"))
	_body(root, Vector3(2.4, 2.4, 2.0), Vector3(0, 1.2, 0))
	return root


## build-9d: the production-chain machines (our own models, tools/make_art.py).
static func machine(kind: String) -> Node3D:
	var root := Node3D.new()
	root.name = kind.capitalize()
	var art := art_model("m_" + kind)
	if art:
		root.add_child(art)
	else:
		_box(root, Vector3(0.7, 0.7, 0.6), Vector3(0, 0.35, 0), mat("b58a5e"))
	var big := kind in ["smokehouse", "oven", "sawmill"]
	_body(root, Vector3(1.5, 1.6, 1.3) if big else Vector3(0.7, 0.9, 0.7), Vector3(0, 0.8 if big else 0.45, 0))
	return root


## build-9c: the working water tower: the big one, on its legs, with a down pipe.
static func water_tower() -> Node3D:
	var root := Node3D.new()
	root.name = "WaterTower"
	var q := q_model("q_watertower.glb", 0.45)
	if q:
		root.add_child(q)
	_cyl(root, 0.06, 0.06, 1.9, Vector3(0, 0.95, 0), mat("7f8a92", 0.4))
	_cyl(root, 0.16, 0.18, 0.1, Vector3(0, 0.05, 0), mat("9c958c", 0.9))
	_body(root, Vector3(1.4, 2.6, 1.4), Vector3(0, 1.3, 0))
	return root


## What's left after chopping a tree: dig it out with the shovel.
static func stump(v: int) -> Node3D:
	var root := Node3D.new()
	root.name = "Stump"
	var bark := mat("7a4e2e")
	_cyl(root, 0.17, 0.21, 0.26, Vector3(0, 0.13, 0), bark)
	_cyl(root, 0.155, 0.155, 0.012, Vector3(0, 0.266, 0), mat("d9b07a"))
	_cyl(root, 0.09, 0.09, 0.014, Vector3(0, 0.268, 0), mat("c49a66"))
	for k in 4:
		var a := k * TAU / 4.0 + v * 0.7
		var r := _cyl(root, 0.035, 0.06, 0.3, Vector3(cos(a) * 0.2, 0.05, sin(a) * 0.2), bark)
		r.rotation = Vector3(0, -a, 1.25)
		r.rotation_order = EULER_ORDER_YXZ
	_body(root, Vector3(0.4, 0.3, 0.4), Vector3(0, 0.15, 0))
	return root


## A clump of tall grass and weeds (cut it with the scythe). No collision: you walk through it.
## build-8l: a wild find on the ground (foraging), by item id. Small, bright and easy to spot.
static func forage(item: String) -> Node3D:
	var root := Node3D.new()
	root.name = "Forage"
	var leaf := mat("4f8f36", 0.9)
	match item:
		"morel":
			for k in 3:
				var o := Vector3(cos(k * 2.1) * 0.08, 0, sin(k * 2.1) * 0.08)
				_cyl(root, 0.025, 0.03, 0.06, o + Vector3(0, 0.03, 0), mat("efe2c0"))
				var cap := _ball(root, 0.045, o + Vector3(0, 0.1, 0), mat("8a6a44", 0.95))
				cap.scale = Vector3(0.85, 1.5, 0.85)
		"chanterelle":
			for k in 4:
				var o := Vector3(cos(k * 1.7) * 0.09, 0, sin(k * 1.7) * 0.09)
				_cyl(root, 0.06, 0.02, 0.08, o + Vector3(0, 0.05, 0), mat("f0b030", 0.8))
		"dandelion", "wildflower":
			var cols := ["f5d22a"] if item == "dandelion" else ["e86a9a", "f5f0e8", "9a7ad8", "f5d22a"]
			for k in 6:
				var a := k * 1.05
				var o := Vector3(cos(a) * 0.1, 0, sin(a) * 0.1)
				_cyl(root, 0.006, 0.006, 0.14, o + Vector3(0, 0.07, 0), leaf)
				_ball(root, 0.03, o + Vector3(0, 0.15, 0), mat(cols[k % cols.size()], 0.8))
			var l := _ball(root, 0.09, Vector3(0, 0.02, 0), leaf)
			l.scale = Vector3(1.2, 0.3, 1.2)
		"blackberry", "holly":
			var bush := _ball(root, 0.16, Vector3(0, 0.12, 0), mat("3f7a2e" if item == "blackberry" else "2f6a2a", 0.9))
			bush.scale = Vector3(1.0, 0.75, 1.0)
			var berry := mat("3a1e3a" if item == "blackberry" else "d0302a", 0.5)
			for k in 9:
				var a := k * 0.7
				_ball(root, 0.025, Vector3(cos(a) * 0.13, 0.12 + sin(k * 1.3) * 0.06, sin(a) * 0.13), berry)
		"hazelnut":
			for k in 5:
				_ball(root, 0.035, Vector3(cos(k * 1.3) * 0.07, 0.03, sin(k * 1.3) * 0.07), mat("a8743c", 0.6))
			var l := _ball(root, 0.1, Vector3(0, 0.015, 0), leaf)
			l.scale = Vector3(1.3, 0.2, 1.3)
		"pinecone":
			for k in 2:
				var c := _cyl(root, 0.0, 0.05, 0.12, Vector3(k * 0.09 - 0.045, 0.05, k * 0.05), mat("7a5236", 0.9))
				c.rotation.z = 1.3
		_:
			_ball(root, 0.06, Vector3(0, 0.06, 0), leaf)
	return root


## build-8l: the fishing rod, built here like the other hand-held tools' convention: grip at the
## origin, the rod along +Z (tip at ROD_LEN), a little reel near the grip.
const ROD_LEN := 0.95
static func fishing_rod() -> Node3D:
	var root := Node3D.new()
	root.name = "Rod"
	var r := _cyl(root, 0.006, 0.014, ROD_LEN, Vector3(0, 0, ROD_LEN * 0.5), mat("8a5a36", 0.6))
	r.rotation.x = PI / 2.0
	var g := _cyl(root, 0.018, 0.018, 0.16, Vector3(0, 0, 0.06), mat("3a2a22", 0.8))
	g.rotation.x = PI / 2.0
	var reel := _cyl(root, 0.03, 0.03, 0.02, Vector3(0, -0.035, 0.14), mat("c8c2b8", 0.3))
	reel.rotation.z = PI / 2.0
	return root


static func weed(v: int) -> Node3D:
	var root := Node3D.new()
	root.name = "Weed"
	var rng := RandomNumberGenerator.new()
	rng.seed = v * 977 + 13
	var blade := mat("5f9a35", 0.9, "leafsGreen")
	var dark := mat("4a7f2b", 0.9, "leafsDark")
	for k in 11:
		var mi := MeshInstance3D.new()
		var pm := PrismMesh.new()
		pm.size = Vector3(0.09, rng.randf_range(0.32, 0.55), 0.02)
		pm.material = blade if k % 2 == 0 else dark
		mi.mesh = pm
		var a := rng.randf() * TAU
		var d := rng.randf_range(0.0, 0.22)
		mi.position = Vector3(cos(a) * d, pm.size.y * 0.5, sin(a) * d)
		mi.rotation = Vector3(rng.randf_range(-0.35, 0.35), rng.randf() * TAU, rng.randf_range(-0.35, 0.35))
		root.add_child(mi)
	if v % 2 == 0:
		for k in 2:
			var mi := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.045
			sm.height = 0.07
			sm.radial_segments = 6
			sm.rings = 3
			sm.material = mat("f2c94c", 0.7)
			mi.mesh = sm
			mi.position = Vector3(-0.1 + k * 0.17, 0.42 - k * 0.08, 0.05 * k)
			root.add_child(mi)
	return root


## Storage shed: a plank shed with a lean-to roof and a double door (2 x 2 tiles, door faces +Z).
static func shed() -> Node3D:
	var q := q_model("q_smallbarn.glb", 0.27, "b27a48")
	if q:
		var r := Node3D.new()
		r.name = "Shed"
		r.add_child(q)
		barrel(r, Vector3(0.68, 0, 0.92), 0.12)
		crate(r, Vector3(-0.7, 0, 0.95), 0.22, 0.3)
		_body(r, Vector3(1.6, 1.4, 1.65), Vector3(0, 0.7, 0))
		return r
	var root := Node3D.new()
	root.name = "Shed"
	var wall := mat("b27a48")
	var plank := mat("9a6536")
	var trim := mat("f3ead8")
	_box(root, Vector3(1.62, 0.1, 1.32), Vector3(0, 0.05, 0), mat("a39b90", 0.95))
	_box(root, Vector3(1.5, 1.15, 1.2), Vector3(0, 0.67, 0), wall)
	for k in 7:
		_box(root, Vector3(0.025, 1.15, 1.22), Vector3(-0.66 + k * 0.22, 0.67, 0), plank)
	# Lean-to roof: high at the front, sloping down to the back.
	var roof: Material = _look("M_Shingle")
	var r := _box(root, Vector3(1.78, 0.07, 1.55), Vector3(0, 1.43, 0.0), roof if roof else mat("4f4844"))
	r.rotation.x = -0.28
	_box(root, Vector3(1.5, 0.32, 0.04), Vector3(0, 1.32, 0.6), wall)
	# Double door with X braces.
	_box(root, Vector3(0.86, 0.92, 0.04), Vector3(0, 0.56, 0.61), trim)
	for sx in [-0.21, 0.21]:
		_box(root, Vector3(0.38, 0.84, 0.04), Vector3(sx, 0.56, 0.625), mat("c98a4b"))
		for sg in [-1, 1]:
			var x := _box(root, Vector3(0.5, 0.05, 0.02), Vector3(sx, 0.56, 0.65), trim)
			x.rotation.z = sg * 1.15
	_box(root, Vector3(0.05, 0.12, 0.03), Vector3(0, 0.6, 0.66), mat("4a4a4f", 0.5))
	# A little window on the side and some tools leaning by the door.
	_box(root, Vector3(0.04, 0.32, 0.38), Vector3(0.76, 0.85, -0.1), trim)
	_box(root, Vector3(0.05, 0.24, 0.3), Vector3(0.765, 0.85, -0.1), mat("9fd3e8", 0.15))
	var handle := _box(root, Vector3(0.035, 0.9, 0.035), Vector3(-0.62, 0.45, 0.72), mat("c98a4b"))
	handle.rotation.x = -0.25
	_box(root, Vector3(0.16, 0.2, 0.03), Vector3(-0.62, 0.06, 0.82), mat("9aa3ad", 0.5))
	barrel(root, Vector3(0.62, 0, 0.78), 0.12)
	_body(root, Vector3(1.55, 1.4, 1.25), Vector3(0, 0.7, 0))
	return root


## Chicken coop: a little raised hen house with a ramp (2 x 2 tiles, door faces local +Z).
static func coop() -> Node3D:
	var q := q_model("q_chickencoop.glb", 0.56, "f0e2c4")
	if q:
		var r := Node3D.new()
		r.name = "Coop"
		r.add_child(q)
		_body(r, Vector3(1.25, 1.1, 1.1), Vector3(0, 0.55, 0))
		return r
	var root := Node3D.new()
	root.name = "Coop"
	var wood := mat("8a5a36")
	var wall := mat("f0e2c4")
	var trim := mat("b8643c")
	for sx in [-0.45, 0.45]:
		for sz in [-0.33, 0.33]:
			_box(root, Vector3(0.09, 0.38, 0.09), Vector3(sx, 0.19, sz), wood)
	_box(root, Vector3(1.16, 0.06, 0.9), Vector3(0, 0.38, 0), wood)
	_box(root, Vector3(1.1, 0.66, 0.84), Vector3(0, 0.74, 0), wall)
	for k in 3:
		_box(root, Vector3(1.12, 0.025, 0.86), Vector3(0, 0.55 + k * 0.2, 0), mat("e2cfa8"))
	for sx in [-0.55, 0.55]:
		for sz in [-0.42, 0.42]:
			_box(root, Vector3(0.07, 0.68, 0.07), Vector3(sx, 0.74, sz), trim)
	var roof := MeshInstance3D.new()
	var pm := PrismMesh.new()
	pm.size = Vector3(1.36, 0.5, 1.08)
	roof.mesh = pm
	roof.material_override = mat("b8432f")
	roof.position.y = 1.32
	root.add_child(roof)
	_box(root, Vector3(0.3, 0.34, 0.03), Vector3(0, 0.62, 0.43), mat("4f3a2a"))
	_box(root, Vector3(0.38, 0.05, 0.04), Vector3(0, 0.81, 0.44), trim)
	# Ramp down to the ground, with little cleats.
	var ramp := Node3D.new()
	ramp.position = Vector3(0, 0.22, 0.74)
	ramp.rotation.x = 0.62
	root.add_child(ramp)
	_box(ramp, Vector3(0.26, 0.03, 0.72), Vector3.ZERO, mat("c98a4b"))
	for k in 4:
		_box(ramp, Vector3(0.26, 0.025, 0.03), Vector3(0, 0.025, -0.27 + k * 0.18), wood)
	# Nest box on the side, with a lid.
	_box(root, Vector3(0.28, 0.32, 0.56), Vector3(0.69, 0.66, 0), wall)
	var lid := _box(root, Vector3(0.34, 0.04, 0.62), Vector3(0.71, 0.85, 0), trim)
	lid.rotation.z = -0.35
	_box(root, Vector3(0.18, 0.16, 0.03), Vector3(-0.3, 0.9, 0.43), mat("9fd3e8", 0.15))
	_body(root, Vector3(1.25, 1.3, 1.0), Vector3(0, 0.65, 0))
	return root


## A red gambrel-roof barn with a big X-braced door (3 x 3 tiles, door faces local +Z).
static func barn() -> Node3D:
	var q := q_model("q_barn.glb", 0.33, "b8473a")
	if q:
		var r := Node3D.new()
		r.name = "Barn"
		r.add_child(q)
		hay_bale(r, Vector3(-1.05, 0, 1.6), 0.4, 0.24)
		hay_bale(r, Vector3(-0.6, 0, 1.75), -0.3, 0.22)
		_body(r, Vector3(2.6, 1.6, 2.5), Vector3(0, 0.8, 0))
		return r
	var root := Node3D.new()
	root.name = "Barn"
	var red := mat("b8473a")
	var white := mat("f7efe0")
	_box(root, Vector3(2.66, 0.14, 2.46), Vector3(0, 0.07, 0), mat("a39b90", 0.95))
	_box(root, Vector3(2.5, 1.3, 2.3), Vector3(0, 0.79, 0), red)
	# Gable ends: the gambrel outline, extruded front to back.
	var gable := CSGPolygon3D.new()
	gable.polygon = PackedVector2Array([Vector2(-1.25, 0), Vector2(1.25, 0), Vector2(0.8, 0.72), Vector2(0, 1.02), Vector2(-0.8, 0.72)])
	gable.depth = 2.3
	gable.material = red
	gable.position = Vector3(0, 1.44, 1.15)
	root.add_child(gable)
	# Roof: steep lower slopes, shallow upper ones, with a little overhang.
	var roof: Material = _look("M_Shingle")
	if roof == null:
		roof = mat("4f4844")
	var base := 1.44
	for s in [-1, 1]:
		var lo := _box(root, Vector3(1.06, 0.08, 2.62), Vector3(s * 1.1, base + 0.36, 0), roof)
		lo.rotation.z = -s * atan2(0.86, 0.55)
		lo.position += Vector3(s * 0.045, 0.03, 0)
		var hi := _box(root, Vector3(0.96, 0.08, 2.62), Vector3(s * 0.42, base + 0.9, 0), roof)
		hi.rotation.z = -s * atan2(0.32, 0.85)
		hi.position += Vector3(s * 0.015, 0.045, 0)
	_box(root, Vector3(0.12, 0.1, 2.66), Vector3(0, base + 1.07, 0), mat("3a3330"))
	# White trim: corners and a band under the roof.
	for sx in [-1.25, 1.25]:
		for sz in [-1.15, 1.15]:
			_box(root, Vector3(0.1, 1.3, 0.1), Vector3(sx, 0.79, sz), white)
	_box(root, Vector3(2.6, 0.08, 0.05), Vector3(0, 1.42, 1.17), white)
	# The big door: white frame, darker panel, X braces.
	_box(root, Vector3(1.12, 1.08, 0.04), Vector3(0, 0.68, 1.16), white)
	_box(root, Vector3(0.96, 0.94, 0.05), Vector3(0, 0.68, 1.17), mat("a33b30"))
	for sgn in [-1, 1]:
		var x := _box(root, Vector3(1.28, 0.08, 0.03), Vector3(0, 0.68, 1.2), white)
		x.rotation.z = sgn * 0.78
	_box(root, Vector3(0.03, 0.94, 0.03), Vector3(0, 0.68, 1.205), white)
	# Hay loft door and side windows.
	_box(root, Vector3(0.5, 0.46, 0.04), Vector3(0, base + 0.42, 1.16), white)
	_box(root, Vector3(0.38, 0.34, 0.05), Vector3(0, base + 0.42, 1.17), mat("e9c15a"))
	for sx in [-1.26, 1.26]:
		for sz in [-0.55, 0.55]:
			_box(root, Vector3(0.04, 0.36, 0.36), Vector3(sx, 0.95, sz), white)
			_box(root, Vector3(0.05, 0.26, 0.26), Vector3(sx, 0.95, sz), mat("9fd3e8", 0.15))
	hay_bale(root, Vector3(-1.0, 0, 1.55), 0.4, 0.24)
	_body(root, Vector3(2.6, 1.6, 2.4), Vector3(0, 0.8, 0))
	return root


## Wooden trough on short legs (the water inside is drawn by the animals).
static func trough_base() -> Node3D:
	var root := Node3D.new()
	root.name = "Trough"
	var wood := mat("8a5a36")
	_box(root, Vector3(1.1, 0.2, 0.36), Vector3(0, 0.18, 0), mat("a8754a"))
	for sx in [-0.45, 0.45]:
		_box(root, Vector3(0.08, 0.1, 0.4), Vector3(sx, 0.05, 0), wood)
	_body(root, Vector3(1.15, 0.4, 0.4), Vector3(0, 0.2, 0))
	return root


## Hay feeder: wooden manger on legs with slatted sides (long axis along local Z).
static func feeder() -> Node3D:
	var root := Node3D.new()
	root.name = "Feeder"
	var wood := mat("a8754a")
	var dark := mat("6b4528")
	_box(root, Vector3(0.36, 0.06, 0.95), Vector3(0, 0.3, 0), wood)
	for sx in [-1, 1]:
		var side := _box(root, Vector3(0.04, 0.2, 0.95), Vector3(sx * 0.18, 0.42, 0), wood)
		side.rotation.z = sx * -0.35
		for sz in [-1, 1]:
			_box(root, Vector3(0.06, 0.32, 0.06), Vector3(sx * 0.14, 0.14, sz * 0.4), dark)
	for sz in [-1, 1]:
		_box(root, Vector3(0.4, 0.2, 0.04), Vector3(0, 0.4, sz * 0.46), wood)
	_body(root, Vector3(0.45, 0.6, 1.0), Vector3(0, 0.3, 0))
	return root


## A village cottage for the countryside around the farm (no collision).
static func cottage(v: int) -> Node3D:
	var root := Node3D.new()
	var walls := mat(["f1e4c8", "e8d6b5", "f4ece0"][v % 3])
	var roof: Material = _look(["M_RoofTile", "M_RoofWood", "M_RoofTile"][v % 3])
	_box(root, Vector3(1.6, 0.9, 1.2), Vector3(0, 0.45, 0), walls)
	var pm := PrismMesh.new()
	pm.size = Vector3(1.5, 0.7, 1.8)
	var r := MeshInstance3D.new()
	r.mesh = pm
	r.material_override = roof if roof else mat("a94c35")
	r.rotation.y = PI / 2.0
	r.position.y = 1.25
	root.add_child(r)
	_box(root, Vector3(0.32, 0.55, 0.04), Vector3(0.3, 0.28, 0.61), mat("8a5a36"))
	_box(root, Vector3(0.3, 0.26, 0.04), Vector3(-0.35, 0.55, 0.61), mat("9fd3e8", 0.15))
	_box(root, Vector3(0.18, 0.5, 0.18), Vector3(-0.45, 1.5, -0.2), mat("a0503a"))
	return root


## A wooden sign + mailbox where the truck parks.
static func truck_stop() -> Node3D:
	var root := Node3D.new()
	root.name = "TruckStop"
	var wood := mat("8a5a36")
	_box(root, Vector3(0.08, 0.9, 0.08), Vector3(0.62, 0.45, 0.62), wood)
	_box(root, Vector3(0.55, 0.3, 0.05), Vector3(0.62, 0.85, 0.62), mat("f0a529"))
	var mb := art_model("mailbox")
	if mb:
		mb.position = Vector3(-0.62, 0, 0.62)
		mb.scale = Vector3.ONE * 0.9
		root.add_child(mb)
		return root
	_box(root, Vector3(0.06, 0.6, 0.06), Vector3(-0.62, 0.3, 0.62), wood)
	_box(root, Vector3(0.22, 0.16, 0.3), Vector3(-0.62, 0.66, 0.62), mat("c0392b"))
	return root


## The raised soil bed around a field: w x h build tiles, sitting on the grass.
## big: a big field (build 7j) gets a weathered grey fence, so it reads apart from a garden.
## build-8y: a claw hammer for the farmer's hand (wooden handle, iron head), grip at the origin.
static func hammer() -> Node3D:
	var root := Node3D.new()
	_box(root, Vector3(0.05, 0.42, 0.05), Vector3(0, 0.12, 0), mat("a0714a"))
	_box(root, Vector3(0.2, 0.08, 0.08), Vector3(0.03, 0.33, 0), mat("5b6168", 0.4))
	return root


## build-8z: a wicker basket with what you carry heaped in it (up to 7 pieces, one colour each).
## Origin at the grip (the top of the handle).
static func basket(colors: Array) -> Node3D:
	var root := Node3D.new()
	var wicker := mat("b9854f", 0.9)
	var rim := mat("8a5a36", 0.9)
	var hoop := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.105
	tm.outer_radius = 0.125
	tm.rings = 20
	tm.ring_segments = 6
	tm.material = rim
	hoop.mesh = tm
	hoop.rotation.x = PI / 2.0
	hoop.position.y = -0.12
	root.add_child(hoop)
	_cyl(root, 0.135, 0.1, 0.12, Vector3(0, -0.2, 0), wicker)
	_cyl(root, 0.145, 0.145, 0.025, Vector3(0, -0.145, 0), rim)
	_cyl(root, 0.118, 0.118, 0.012, Vector3(0, -0.19, 0), rim)
	for i in mini(7, colors.size()):
		var a := TAU * i / 6.0
		var at := Vector3(0, -0.095, 0) if i == 6 else Vector3(cos(a) * 0.075, -0.125, sin(a) * 0.075)
		_ball(root, 0.048, at, mat((colors[i] as Color).to_html(false), 0.7))
	return root


## fence: build-8y, which sides get a fence [back, front, left, right]; empty = the default
## (a garden fenced all round with a gap at the front, a big field open for the tractor).
static func field_bed(w: int, h: int, big := false, fence: Array = []) -> Node3D:
	var root := Node3D.new()
	root.name = "FieldBed"
	# Untilled earth, a bit greyer and lighter than tilled soil so your work stands out.
	if not _mats.has("bed_soil"):
		_mats["bed_soil"] = FarmLook._noise_mat("7d6047", "96785a", 0.2, 0.3, 0.75, {"detail": 0.6, "detail_scale": 2.5, "roughness_v": 0.98})
	_box(root, Vector3(w, 0.09, h), Vector3(w * 0.5, 0.045, h * 0.5), _mats["bed_soil"])
	# A few clods and pebbles.
	var rng := RandomNumberGenerator.new()
	rng.seed = w * 31 + h
	var clod := mat("6b4f39", 0.98)
	for k in w * h * 2:
		var mi := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = rng.randf_range(0.025, 0.045)
		sm.height = sm.radius * 1.2
		sm.radial_segments = 5
		sm.rings = 2
		mi.mesh = sm
		mi.material_override = clod
		mi.position = Vector3(rng.randf_range(0.1, w - 0.1), 0.09, rng.randf_range(0.1, h - 0.1))
		root.add_child(mi)
	# A low split-rail fence all round, with an opening in the middle of the front.
	var sides: Array = fence if fence.size() == 4 else ([false, false, false, false] if big else [true, true, true, true])
	if true in sides:
		plot_fence(root, Vector3(-0.06, 0, -0.06), w + 0.12, h + 0.12, not big, "857560" if big else "9a6a42", sides)
	return root


## A low wooden fence round a w x h plot (from corner c): posts about a tile apart, two rails.
## gap: leave an opening in the middle of the front (+z) side.
static func plot_fence(parent: Node3D, c: Vector3, w: float, h: float, gap: bool, hex := "9a6a42", on: Array = [true, true, true, true]) -> void:
	var post_m := mat(hex)
	var rail_m := mat(Color(hex).lightened(0.12).to_html(false))
	var posts: Array[Transform3D] = []
	var post_at := {}
	var rails: Array[Transform3D] = []
	var sides := [[c, Vector3(1, 0, 0), w], [c + Vector3(0, 0, h), Vector3(1, 0, 0), w], [c, Vector3(0, 0, 1), h], [c + Vector3(w, 0, 0), Vector3(0, 0, 1), h]]
	for k in sides.size():
		var start: Vector3 = sides[k][0]
		var dir: Vector3 = sides[k][1]
		var length: float = sides[k][2]
		var n := maxi(1, int(round(length)))
		var seg := length / n
		var mid := n / 2
		if not on[k]:
			continue
		for i in n + 1:
			var pp := start + dir * (i * seg) + Vector3(0, 0.21, 0)
			var pk := Vector2i(roundi(pp.x * 100), roundi(pp.z * 100))
			if post_at.has(pk):
				continue # corners shared by two sides
			post_at[pk] = true
			posts.append(Transform3D(Basis(), pp))
		for i in n:
			if gap and k == 1 and n >= 2 and i == mid:
				continue
			var centre := start + dir * ((i + 0.5) * seg)
			var b := Basis.from_scale(Vector3(seg, 1, 1))
			if dir.x == 0.0:
				b = Basis(Vector3.UP, PI / 2.0) * b
			for y in [0.16, 0.32]:
				rails.append(Transform3D(b, centre + Vector3(0, y, 0)))
	var pm := BoxMesh.new()
	pm.size = Vector3(0.07, 0.42, 0.07)
	pm.material = post_m
	var rm := BoxMesh.new()
	rm.size = Vector3(1.0, 0.05, 0.035)
	rm.material = rail_m
	for pair in [[pm, posts], [rm, rails]]:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = pair[0]
		var items: Array = pair[1]
		mm.instance_count = items.size()
		for i in items.size():
			mm.set_instance_transform(i, items[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.name = "PlotFence"
		parent.add_child(mmi)


# ---------- ground ----------
static func road_tile(kind: String, salt: int) -> Node3D:
	var root := Node3D.new()
	if kind == "road":
		var path: Material = _look("M_Path")
		_box(root, Vector3(1.0, 0.02, 1.0), Vector3(0, 0.012, 0), path if path else mat("d9b47e"))
	else:
		# Stepping stones on the grass.
		var rng := RandomNumberGenerator.new()
		rng.seed = salt
		var sm := mat("b9b2a6", 0.95)
		for i in 3:
			var mi := MeshInstance3D.new()
			var c := CylinderMesh.new()
			c.top_radius = rng.randf_range(0.17, 0.23)
			c.bottom_radius = c.top_radius
			c.height = 0.04
			c.radial_segments = 7
			mi.mesh = c
			mi.material_override = sm
			mi.position = Vector3(rng.randf_range(-0.25, 0.25), 0.02, -0.33 + i * 0.33)
			root.add_child(mi)
	return root


# ---------- props ----------
static func tree(v: int) -> Node3D:
	var root := Node3D.new()
	root.name = "Tree"
	root.add_to_group("sway")
	var k := v % 4
	var sc := 0.95 + 0.1 * float((v * 7) % 3)
	var art := art_model(["tree_round_a", "tree_round_b", "tree_poplar", "tree_pine"][k])
	if art:
		root.add_child(art)
		root.scale = Vector3.ONE * sc
		_body(root, Vector3(0.35, 1.2, 0.35), Vector3(0, 0.6, 0))
		return root
	var bark := mat("7a4e2e")
	if k == 3:
		# A pine: a short trunk and three stacked cones.
		_trunk(root, 0.09, 0.12, 0.6, bark)
		var pine := mat("3f8a35", 0.9, "leafsDark")
		for i in 3:
			var mi := MeshInstance3D.new()
			var c := CylinderMesh.new()
			c.top_radius = 0.0
			c.bottom_radius = [0.62, 0.5, 0.36][i]
			c.height = [0.85, 0.75, 0.65][i]
			c.radial_segments = 8
			c.rings = 1
			c.material = pine
			mi.mesh = c
			mi.position.y = [0.85, 1.3, 1.72][i]
			root.add_child(mi)
	else:
		# A big round broadleaf: a trunk and a cluster of leafy puffs.
		_trunk(root, 0.1, 0.15, 0.95, bark)
		var light := mat("5fae3d", 0.9, "leafsGreen")
		var dark := mat("3f8a35", 0.9, "leafsDark")
		var puffs := [
			[Vector3(0, 1.35, 0), 0.6, light], [Vector3(0.38, 1.18, 0.12), 0.42, dark],
			[Vector3(-0.36, 1.22, -0.14), 0.45, light], [Vector3(0.05, 1.75, -0.05), 0.42, light],
			[Vector3(-0.12, 1.08, 0.34), 0.38, dark], [Vector3(0.2, 1.3, -0.36), 0.36, dark],
		]
		if k == 1:
			puffs.append([Vector3(-0.3, 1.62, 0.2), 0.34, light])
		for pf in puffs:
			var mi := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = pf[1]
			sm.height = pf[1] * 1.8
			sm.radial_segments = 10
			sm.rings = 6
			sm.material = pf[2]
			mi.mesh = sm
			mi.position = pf[0]
			root.add_child(mi)
	root.scale = Vector3.ONE * sc
	_body(root, Vector3(0.35, 1.2, 0.35), Vector3(0, 0.6, 0))
	return root


## build-9a (tester): a planted tree on its way up, g = 0 (just planted) to 1. First a twig with a
## few leaves tied to a stake, then a thin little tree, then a young one of the kind it will be.
static func young_tree(v: int, g: float) -> Node3D:
	if g >= 0.66:
		var big := tree(v)
		big.scale *= lerpf(0.42, 0.62, clampf((g - 0.66) / 0.34, 0.0, 1.0))
		return big
	var root := Node3D.new()
	root.name = "Sapling"
	var small := g < 0.33
	var bark := mat("8a6240")
	var leaf := mat("5fae3d", 0.9, "leafsGreen")
	var dark := mat("3f8a35", 0.9, "leafsDark")
	_ball(root, 0.15, Vector3(0, 0, 0), mat("7a5236", 0.98)).scale = Vector3(1.0, 0.3, 1.0) # the dug earth
	var h := lerpf(0.3, 0.42, g / 0.33) if small else lerpf(0.5, 0.62, (g - 0.33) / 0.33)
	var stem := Node3D.new()
	stem.add_to_group("sway")
	root.add_child(stem)
	_cyl(stem, 0.01 if small else 0.018, 0.016 if small else 0.028, h, Vector3(0, h * 0.5, 0), bark)
	if small:
		for k in 5:
			var a := k * 2.4 + v
			var y := h * (0.45 + 0.13 * k)
			var lf := _ball(stem, 0.06, Vector3(cos(a) * 0.06, y, sin(a) * 0.06), leaf if k % 2 == 0 else dark)
			lf.scale = Vector3(1.25, 0.45, 0.75)
			lf.rotation = Vector3(0, -a, 0.45)
	elif v % 4 == 3: # a pine
		for k in 3:
			_cyl(stem, 0.0, 0.17 - k * 0.04, 0.2, Vector3(0, h * 0.55 + k * 0.12, 0), dark)
	else:
		for p in [[Vector3(0, h, 0), 0.15], [Vector3(0.1, h - 0.08, 0.04), 0.1], [Vector3(-0.09, h - 0.06, -0.05), 0.11], [Vector3(0.0, h + 0.11, -0.02), 0.1]]:
			_ball(stem, p[1], p[0], leaf if p[1] > 0.1 else dark)
	# The stake that holds it straight, and its tie.
	_cyl(root, 0.012, 0.014, h * 0.85, Vector3(0.075, h * 0.42, 0.03), mat("d8b98a"))
	_box(root, Vector3(0.1, 0.018, 0.03), Vector3(0.036, h * 0.62, 0.015), mat("f3ead8"))
	return root


static func _trunk(root: Node3D, top: float, bottom: float, h: float, m: Material) -> void:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = top
	cm.bottom_radius = bottom
	cm.height = h
	cm.radial_segments = 7
	mi.mesh = cm
	mi.material_override = m
	mi.position.y = h * 0.5
	root.add_child(mi)


static func rock(v: int) -> Node3D:
	var path: String = ROCK_MODELS[v % ROCK_MODELS.size()]
	var root := Node3D.new()
	root.name = "Rock"
	if ResourceLoader.exists(path):
		var m := ModelUtil.load_model(path)
		m.scale = Vector3.ONE * 1.3
		root.add_child(m)
	else:
		var mi := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.32 + 0.05 * (v % 3)
		sm.height = sm.radius * 1.3
		sm.radial_segments = 6
		sm.rings = 3
		mi.mesh = sm
		mi.material_override = mat("9c958c", 0.95)
		mi.position.y = 0.12
		mi.rotation.y = v * 1.3
		root.add_child(mi)
	_body(root, Vector3(0.6, 0.5, 0.6), Vector3(0, 0.25, 0))
	return root


# ---------- build-mode helpers ----------
## A see-through copy of a model for placement previews.
## A blueprint: the building in its own colours, see-through and lightly tinted green (fits)
## or red (doesn't), standing on a bright plate showing the ground it will take.
static func ghostify(n: Node, ok: bool) -> void:
	var tint := Color(0.35, 0.95, 0.45) if ok else Color(1.0, 0.3, 0.25)
	var cache := {}
	var lo := Vector3(INF, 0, INF)
	var hi := Vector3(-INF, 0, -INF)
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m3 := mi as MeshInstance3D
		if m3.mesh == null:
			continue
		var src: Material = m3.material_override
		if src == null and m3.mesh.get_surface_count() > 0:
			src = m3.get_surface_override_material(0) if m3.get_surface_override_material(0) else m3.mesh.surface_get_material(0)
		var key := src.get_instance_id() if src else 0
		if not cache.has(key):
			var g := StandardMaterial3D.new()
			var base := Color(0.85, 0.8, 0.72)
			if src is StandardMaterial3D:
				base = (src as StandardMaterial3D).albedo_color
				g.albedo_texture = (src as StandardMaterial3D).albedo_texture
				g.uv1_triplanar = (src as StandardMaterial3D).uv1_triplanar
				g.uv1_scale = (src as StandardMaterial3D).uv1_scale
			var c := base.lerp(tint, 0.28)
			c.a = 0.72
			g.albedo_color = c
			g.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
			g.emission_enabled = true
			g.emission = tint * 0.18
			g.cull_mode = BaseMaterial3D.CULL_BACK
			cache[key] = g
		m3.material_override = cache[key]
		m3.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Footprint: the mesh's box in n's space.
		var xf := m3.transform
		var par := m3.get_parent()
		while par and par != n:
			if par is Node3D:
				xf = (par as Node3D).transform * xf
			par = par.get_parent()
		var bb: AABB = xf * m3.mesh.get_aabb()
		if bb.size.y < 0.02:
			continue
		lo = Vector3(minf(lo.x, bb.position.x), 0, minf(lo.z, bb.position.z))
		hi = Vector3(maxf(hi.x, bb.end.x), 0, maxf(hi.z, bb.end.z))
	for b in n.find_children("*", "CollisionObject3D", true, false):
		b.queue_free()
	if lo.x < hi.x and n is Node3D:
		var sc := (n as Node3D).scale
		var plate := MeshInstance3D.new()
		plate.name = "GhostPlate"
		var pm := PlaneMesh.new()
		pm.size = Vector2(hi.x - lo.x + 0.12, hi.z - lo.z + 0.12)
		plate.mesh = pm
		plate.position = Vector3((lo.x + hi.x) * 0.5, 0.035 / maxf(sc.y, 0.01), (lo.z + hi.z) * 0.5)
		var sm := ShaderMaterial.new()
		sm.shader = FarmLook._shader(PLATE_SHADER)
		sm.set_shader_parameter("tint", tint)
		plate.material_override = sm
		plate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(plate)


## The blueprint's ground plate: a soft fill with a bright dashed border.
const PLATE_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform vec3 tint : source_color;
void fragment() {
	vec2 d = min(UV, 1.0 - UV);
	float e = min(d.x, d.y);
	float border = 1.0 - smoothstep(0.015, 0.03, e);
	float dash = step(0.5, fract((UV.x + UV.y) * 14.0 - TIME * 0.6));
	ALBEDO = mix(tint, vec3(1.0), border * 0.4);
	ALPHA = 0.22 + border * mix(0.55, 0.9, dash);
}
"""


const GRID_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform float half_size = 12.0;
varying vec3 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 g = abs(fract(wpos.xz + 0.5) - 0.5) / fwidth(wpos.xz);
	float line = 1.0 - min(min(g.x, g.y), 1.0);
	float edge = step(half_size - 0.04, max(abs(wpos.x), abs(wpos.z)));
	ALBEDO = vec3(1.0, 0.97, 0.88);
	ALPHA = max(line * 0.45, edge * 0.8);
}
"""


static func grid(size: int) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(size, size)
	mi.mesh = pm
	var sm := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = GRID_SHADER
	sm.shader = sh
	sm.set_shader_parameter("half_size", size * 0.5)
	mi.material_override = sm
	mi.position.y = 0.03
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
