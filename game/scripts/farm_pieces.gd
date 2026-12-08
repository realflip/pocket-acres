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
	_body(root, Vector3(2.5, 1.8, 2.1), Vector3(0, 0.9, 0))
	return root


## A wooden sign + mailbox where the truck parks.
static func truck_stop() -> Node3D:
	var root := Node3D.new()
	root.name = "TruckStop"
	var wood := mat("8a5a36")
	_box(root, Vector3(0.08, 0.9, 0.08), Vector3(0.62, 0.45, 0.62), wood)
	_box(root, Vector3(0.55, 0.3, 0.05), Vector3(0.62, 0.85, 0.62), mat("f0a529"))
	_box(root, Vector3(0.06, 0.6, 0.06), Vector3(-0.62, 0.3, 0.62), wood)
	_box(root, Vector3(0.22, 0.16, 0.3), Vector3(-0.62, 0.66, 0.62), mat("c0392b"))
	return root


## The raised soil bed around a field: w x h build tiles, sitting on the grass.
static func field_bed(w: int, h: int) -> Node3D:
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
	var plank := mat("a8754a")
	var top := mat("c08a58")
	for e in [[Vector3(w + 0.16, 0.2, 0.1), Vector3(w * 0.5, 0.1, -0.03)], [Vector3(w + 0.16, 0.2, 0.1), Vector3(w * 0.5, 0.1, h + 0.03)],
			[Vector3(0.1, 0.2, h), Vector3(-0.03, 0.1, h * 0.5)], [Vector3(0.1, 0.2, h), Vector3(w + 0.03, 0.1, h * 0.5)]]:
		_box(root, e[0], e[1], plank)
		_box(root, e[0] * Vector3(1, 0, 1) + Vector3(0.02, 0.03, 0.02), e[1] + Vector3(0, 0.11, 0), top)
	for cx in [-0.04, w + 0.04]:
		for cz in [-0.04, h + 0.04]:
			_box(root, Vector3(0.16, 0.32, 0.16), Vector3(cx, 0.16, cz), mat("8a5a36"))
	return root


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
	var bark := mat("7a4e2e")
	var k := v % 4
	var sc := 0.95 + 0.1 * float((v * 7) % 3)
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
static func ghostify(n: Node, ok: bool) -> void:
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.45, 0.9, 0.45, 0.45) if ok else Color(0.95, 0.35, 0.3, 0.45)
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_override = m
	for b in n.find_children("*", "CollisionObject3D", true, false):
		b.queue_free()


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
